#!/usr/bin/env bash
# =============================================================================
# Unified Ubuntu Server Installer & Zero-Data-Loss Updater
# Runs the exact same `docker-compose.yml` architecture used by Coolify.
#
# Usage:
#   Install (interactive):     sudo bash scripts/ubuntu.sh
#   Install (non-interactive): sudo bash scripts/ubuntu.sh --non-interactive
#   Update from GitHub:        sudo bash scripts/ubuntu.sh update [--branch main|develop]
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "$APP_DIR"

MODE="install"
NON_INTERACTIVE="false"
TARGET_BRANCH=""

while [ "$#" -gt 0 ]; do
  case "$1" in
    install)
      MODE="install"
      shift
      ;;
    update)
      MODE="update"
      shift
      ;;
    --non-interactive|-y)
      NON_INTERACTIVE="true"
      shift
      ;;
    --branch|-b)
      TARGET_BRANCH="${2:-}"
      if [ -z "$TARGET_BRANCH" ]; then
        printf '\033[1;31m[error]\033[0m --branch requires a branch name (e.g. main or develop)\n' >&2
        exit 1
      fi
      shift 2
      ;;
    --help|-h)
      cat <<'EOF'
Usage:
  sudo bash scripts/ubuntu.sh                  Interactive install (Docker + .env + start)
  sudo bash scripts/ubuntu.sh --non-interactive Non-interactive install using ./.env or defaults
  sudo bash scripts/ubuntu.sh update           Backup SQLite/media, git pull, rebuild & verify
  sudo bash scripts/ubuntu.sh update -b develop Update tracking the develop pre-release branch
EOF
      exit 0
      ;;
    *)
      printf '\033[1;31m[error]\033[0m Unknown option: %s (use --help)\n' "$1" >&2
      exit 1
      ;;
  esac
done

log() {
  printf '\033[1;35m[ubuntu:%s]\033[0m %s\n' "$MODE" "$*"
}

warn() {
  printf '\033[1;33m[warn]\033[0m %s\n' "$*" >&2
}

fail() {
  printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2
  exit 1
}

if [ "$(id -u)" -ne 0 ]; then
  fail "Please run with sudo: sudo bash scripts/ubuntu.sh${MODE:+ $MODE}"
fi

if [ ! -f "$APP_DIR/docker-compose.yml" ] || [ ! -f "$APP_DIR/Dockerfile" ]; then
  fail "Run this script from inside the cloned repository root."
fi

read_env_var() {
  local key="$1"
  local file="${2:-.env}"
  [ -f "$file" ] || return 0
  awk -v k="$key" '
    BEGIN { FS="=" }
    $0 ~ "^" k "=" {
      sub("^" k "=", "", $0)
      val = $0
    }
    END { print val }
  ' "$file" | tr -d '\r'
}

upsert_env_var() {
  local key="$1"
  local value="$2"
  local file="${3:-.env}"
  local clean_val
  clean_val="$(printf '%s' "$value" | tr -d '\r\n')"
  local tmp_file
  tmp_file="$(mktemp)"
  if [ -f "$file" ]; then
    awk -v k="$key" '$0 ~ "^" k "=" { next } { print }' "$file" > "$tmp_file"
  fi
  printf '%s=%s\n' "$key" "$clean_val" >> "$tmp_file"
  mv "$tmp_file" "$file"
  chmod 600 "$file"
}

remove_env_var() {
  local key="$1"
  local file="${2:-.env}"
  [ -f "$file" ] || return 0
  local tmp_file
  tmp_file="$(mktemp)"
  awk -v k="$key" '$0 ~ "^" k "=" { next } { print }' "$file" > "$tmp_file"
  mv "$tmp_file" "$file"
  chmod 600 "$file"
}

detect_server_ip() {
  local ip=""
  if command -v hostname >/dev/null 2>&1; then
    ip="$(hostname -I 2>/dev/null | awk '{print $1}' || true)"
  fi
  printf '%s' "${ip:-127.0.0.1}"
}

ask_tty() {
  local prompt="$1"
  local default_val="$2"
  local result=""
  if [ "$NON_INTERACTIVE" = "true" ] || [ ! -r /dev/tty ]; then
    printf '%s' "$default_val"
    return 0
  fi
  if [ -n "$default_val" ]; then
    printf '%s [%s]: ' "$prompt" "$default_val" >/dev/tty
  else
    printf '%s: ' "$prompt" >/dev/tty
  fi
  IFS= read -r result </dev/tty || true
  printf '%s' "${result:-$default_val}"
}

ask_secret_tty() {
  local prompt="$1"
  local result=""
  if [ "$NON_INTERACTIVE" = "true" ] || [ ! -r /dev/tty ]; then
    printf ''
    return 0
  fi
  printf '%s: ' "$prompt" >/dev/tty
  IFS= read -rs result </dev/tty || true
  printf '\n' >/dev/tty
  printf '%s' "$result"
}

wait_for_readyz() {
  local host_port="$1"
  local ready_url="http://127.0.0.1:${host_port}/api/readyz"
  local health_url="http://127.0.0.1:${host_port}/api/healthz"
  log "Waiting for readiness at ${ready_url} ..."
  for _ in $(seq 1 40); do
    if curl -fsS "$ready_url" 2>/dev/null | grep -q '"status":"ready"'; then
      HEALTH_JSON="$(curl -fsS "$health_url" 2>/dev/null || echo '{}')"
      return 0
    fi
    sleep 3
  done
  warn "Readiness check timed out after 120s. Recent app logs:"
  docker compose --env-file "$ENV_FILE" logs --tail=40 app || true
  fail "Application container started, but /api/readyz is not ready."
}

ENV_FILE="$APP_DIR/.env"
HEALTH_JSON="{}"

if [ "$MODE" = "install" ]; then
  log "Ensuring Ubuntu prerequisites (curl, git, openssl, ca-certificates)..."
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq ca-certificates curl git openssl >/dev/null

  if ! command -v docker >/dev/null 2>&1; then
    log "Installing Docker Engine + Compose v2..."
    curl -fsSL https://get.docker.com | sh
    systemctl enable --now docker
  elif ! systemctl is-active --quiet docker 2>/dev/null; then
    systemctl start docker || true
  fi

  if ! docker compose version >/dev/null 2>&1; then
    apt-get update -qq
    apt-get install -y -qq docker-compose-plugin >/dev/null
  fi

  if [ ! -f "$ENV_FILE" ]; then
    cp "$APP_DIR/.env.example" "$ENV_FILE"
    chmod 600 "$ENV_FILE"
    log "Created $ENV_FILE from .env.example"
  fi
  remove_env_var "COMPOSE_FILE" "$ENV_FILE"

  DETECTED_IP="$(detect_server_ip)"
  EXISTING_PORT="$(read_env_var HOST_PORT "$ENV_FILE")"
  EXISTING_URL="$(read_env_var APP_URL "$ENV_FILE")"
  EXISTING_USER="$(read_env_var ADMIN_BOOTSTRAP_USERNAME "$ENV_FILE")"
  EXISTING_EMAIL="$(read_env_var ADMIN_BOOTSTRAP_EMAIL "$ENV_FILE")"
  EXISTING_SECRET="$(read_env_var SESSION_SECRET "$ENV_FILE")"
  EXISTING_REDIS="$(read_env_var REDIS_PASSWORD "$ENV_FILE")"
  EXISTING_PASS="$(read_env_var ADMIN_BOOTSTRAP_PASSWORD "$ENV_FILE")"

  DEFAULT_PORT="${EXISTING_PORT:-3000}"
  if [ -z "$EXISTING_URL" ] || [ "$EXISTING_URL" = "http://localhost:3000" ]; then
    DEFAULT_URL="http://${DETECTED_IP}:${DEFAULT_PORT}"
  else
    DEFAULT_URL="$EXISTING_URL"
  fi

  if [ "$NON_INTERACTIVE" = "false" ] && [ -r /dev/tty ]; then
    printf '\n' >/dev/tty
    log "Configure environment variables (press Enter to keep [default]):"
    APP_URL_IN="$(ask_tty "1) Public Site URL (e.g. https://yourdomain.com or http://${DETECTED_IP}:3000)" "$DEFAULT_URL")"
    HOST_PORT_IN="$(ask_tty "2) Host Port" "$DEFAULT_PORT")"
    if ! printf '%s' "$HOST_PORT_IN" | grep -Eq '^[0-9]+$' || [ "$HOST_PORT_IN" -lt 1 ] || [ "$HOST_PORT_IN" -gt 65535 ]; then
      fail "Invalid port number: $HOST_PORT_IN"
    fi
    ADMIN_USER_IN="$(ask_tty "3) Admin Username" "${EXISTING_USER:-admin}")"
    ADMIN_EMAIL_IN="$(ask_tty "4) Admin Email" "${EXISTING_EMAIL:-miladalefbusiness@gmail.com}")"
    ADMIN_PASS_IN="$EXISTING_PASS"
    if [ -z "$EXISTING_PASS" ]; then
      ADMIN_PASS_IN="$(ask_secret_tty "5) Initial Admin Password (min 12 chars, or press Enter to set via /admin/login web UI)")"
      if [ -n "$ADMIN_PASS_IN" ] && [ "${#ADMIN_PASS_IN}" -lt 12 ]; then
        fail "Admin password must be at least 12 characters (or leave empty to set on /admin/login)."
      fi
    fi
  else
    APP_URL_IN="$DEFAULT_URL"
    HOST_PORT_IN="$DEFAULT_PORT"
    ADMIN_USER_IN="${EXISTING_USER:-admin}"
    ADMIN_EMAIL_IN="${EXISTING_EMAIL:-miladalefbusiness@gmail.com}"
    ADMIN_PASS_IN="$EXISTING_PASS"
  fi

  APP_URL_IN="${APP_URL_IN%/}"
  SESSION_VAL="$EXISTING_SECRET"
  if [ -z "$SESSION_VAL" ] || [ "${#SESSION_VAL}" -lt 32 ]; then
    SESSION_VAL="$(openssl rand -hex 32)"
    log "Generated 64-char SESSION_SECRET."
  fi

  REDIS_VAL="$EXISTING_REDIS"
  if [ -z "$REDIS_VAL" ] || [ "${#REDIS_VAL}" -lt 16 ]; then
    REDIS_VAL="$(openssl rand -hex 24)"
    log "Generated 48-char REDIS_PASSWORD."
  fi

  upsert_env_var "NODE_ENV" "production" "$ENV_FILE"
  upsert_env_var "PORT" "3000" "$ENV_FILE"
  upsert_env_var "HOST_PORT" "$HOST_PORT_IN" "$ENV_FILE"
  upsert_env_var "APP_URL" "$APP_URL_IN" "$ENV_FILE"
  upsert_env_var "DATABASE_URL" "file:/data/database/portfolio.sqlite" "$ENV_FILE"
  upsert_env_var "STORAGE_ROOT" "/data/storage" "$ENV_FILE"
  upsert_env_var "AUTO_SEED" "true" "$ENV_FILE"
  upsert_env_var "SESSION_SECRET" "$SESSION_VAL" "$ENV_FILE"
  upsert_env_var "REDIS_PASSWORD" "$REDIS_VAL" "$ENV_FILE"
  upsert_env_var "ADMIN_BOOTSTRAP_USERNAME" "$ADMIN_USER_IN" "$ENV_FILE"
  upsert_env_var "ADMIN_BOOTSTRAP_EMAIL" "$ADMIN_EMAIL_IN" "$ENV_FILE"
  if [ -n "$ADMIN_PASS_IN" ]; then
    upsert_env_var "ADMIN_BOOTSTRAP_PASSWORD" "$ADMIN_PASS_IN" "$ENV_FILE"
  fi

  log "Validating docker-compose.yml and starting production stack..."
  docker compose --env-file "$ENV_FILE" config --quiet
  docker compose --env-file "$ENV_FILE" pull redis >/dev/null 2>&1 || true
  docker compose --env-file "$ENV_FILE" up -d --build --remove-orphans

  wait_for_readyz "$HOST_PORT_IN"

  printf '\n=============================================================================\n'
  printf ' Deployment Complete — Portfolio & Lightweight CMS is LIVE\n'
  printf '=============================================================================\n'
  printf ' Public URL   : %s\n' "$APP_URL_IN"
  printf ' Local Bind   : http://%s:%s\n' "$DETECTED_IP" "$HOST_PORT_IN"
  printf ' Admin Login  : %s/admin/login\n' "$APP_URL_IN"
  printf ' Health       : %s\n' "$HEALTH_JSON"
  printf ' Env File     : %s\n' "$ENV_FILE"
  printf ' Update Cmd   : sudo bash %s/scripts/ubuntu.sh update\n' "$APP_DIR"
  printf '=============================================================================\n\n'
else
  [ -f "$ENV_FILE" ] || fail "$ENV_FILE not found. Run 'sudo bash scripts/ubuntu.sh' first."
  command -v docker >/dev/null 2>&1 || fail "Docker must be installed first."
  docker compose version >/dev/null 2>&1 || fail "Docker Compose v2 plugin is required."
  remove_env_var "COMPOSE_FILE" "$ENV_FILE"

  if [ -z "$TARGET_BRANCH" ]; then
    TARGET_BRANCH="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "main")"
    if [ "$TARGET_BRANCH" = "HEAD" ] || [ -z "$TARGET_BRANCH" ]; then
      TARGET_BRANCH="main"
    fi
  fi

  HOST_PORT_VAL="$(read_env_var HOST_PORT "$ENV_FILE")"
  HOST_PORT_VAL="${HOST_PORT_VAL:-3000}"

  if docker compose --env-file "$ENV_FILE" ps --status running --services 2>/dev/null | grep -qx 'app'; then
    log "Taking pre-update WAL SQLite + media backup..."
    docker compose --env-file "$ENV_FILE" exec -T app ./scripts/backup.sh || warn "Backup returned non-zero; continuing update."
  fi

  log "Pulling latest code from origin/${TARGET_BRANCH}..."
  git fetch origin "$TARGET_BRANCH"
  git checkout "$TARGET_BRANCH"
  git pull --ff-only origin "$TARGET_BRANCH"

  log "Rebuilding unified docker-compose.yml stack (keeping .env & volumes)..."
  docker compose --env-file "$ENV_FILE" up -d --build --remove-orphans
  docker image prune -f >/dev/null 2>&1 || true

  wait_for_readyz "$HOST_PORT_VAL"
  COMMIT_SHA="$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")"
  log "Updated cleanly to '${TARGET_BRANCH}' (${COMMIT_SHA}) — ${HEALTH_JSON}"
fi
