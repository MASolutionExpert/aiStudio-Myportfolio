#!/usr/bin/env bash
# =============================================================================
# Unified Ubuntu Server Installer & Zero-Data-Loss Updater
# Runs the exact same `docker-compose.yml` used by Coolify, binds the app
# strictly to 127.0.0.1 (no public :3000), and configures Nginx + Let's Encrypt
# HTTPS on ports 80/443 automatically for your custom domain.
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
  sudo bash scripts/ubuntu.sh                  Guided install (Docker + Nginx + Let's Encrypt SSL)
  sudo bash scripts/ubuntu.sh --non-interactive Non-interactive install reading ./.env
  sudo bash scripts/ubuntu.sh update           Backup DB/media, git pull, rebuild & verify HTTPS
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

detect_public_ip() {
  local ip=""
  ip="$(curl -4fsS --max-time 4 https://api.ipify.org 2>/dev/null || true)"
  if [ -z "$ip" ] && command -v hostname >/dev/null 2>&1; then
    ip="$(hostname -I 2>/dev/null | awk '{print $1}' || true)"
  fi
  printf '%s' "${ip:-YOUR_SERVER_IP}"
}

normalize_domain() {
  local raw="$1"
  raw="$(printf '%s' "$raw" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')"
  raw="${raw#http://}"
  raw="${raw#https://}"
  raw="${raw%%/*}"
  raw="${raw%%:*}"
  printf '%s' "$raw"
}

validate_domain() {
  local dom="$1"
  [ -n "$dom" ] || return 1
  if printf '%s' "$dom" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$'; then
    return 1
  fi
  if [ "$dom" = "localhost" ]; then
    return 1
  fi
  printf '%s' "$dom" | grep -Eq '^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?(\.[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?)+$'
}

pick_loopback_port() {
  local preferred="${1:-3000}"
  if ! command -v ss >/dev/null 2>&1; then
    printf '%s' "$preferred"
    return 0
  fi
  local p="$preferred"
  while [ "$p" -le 3050 ]; do
    if ! ss -tln 2>/dev/null | grep -qE "[:.]${p}[[:space:]]"; then
      printf '%s' "$p"
      return 0
    fi
    p=$((p + 1))
  done
  printf '%s' "$preferred"
}

run_git() {
  local repo_owner
  repo_owner="$(stat -c '%U' "$APP_DIR" 2>/dev/null || echo "root")"
  if [ "$repo_owner" != "root" ] && id "$repo_owner" >/dev/null 2>&1 && command -v runuser >/dev/null 2>&1; then
    runuser -u "$repo_owner" -- git -C "$APP_DIR" "$@"
  else
    git -c safe.directory="$APP_DIR" -C "$APP_DIR" "$@"
  fi
}

detect_apt_mirror() {
  if curl -4fsSI --max-time 6 "http://deb.debian.org/debian/dists/bookworm/InRelease" >/dev/null 2>&1; then
    printf ''
    return 0
  fi
  for candidate in \
    "https://deb.debian.org/debian" \
    "https://mirrors.edge.kernel.org/debian" \
    "http://ftp.de.debian.org/debian"; do
    if curl -4fsSI --max-time 6 "${candidate}/dists/bookworm/InRelease" >/dev/null 2>&1; then
      printf '%s' "$candidate"
      return 0
    fi
  done
  printf ''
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

write_nginx_http_config() {
  local conf_path="$1"
  local server_names="$2"
  local host_port="$3"
  cat > "$conf_path" <<EOF
server {
    listen 80;
    listen [::]:80;
    server_name ${server_names};

    server_tokens off;
    client_max_body_size 32m;

    location / {
        proxy_pass http://127.0.0.1:${host_port};
        proxy_http_version 1.1;
        proxy_set_header Host \$http_host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_set_header X-Forwarded-Host \$http_host;
        proxy_set_header X-Forwarded-Port \$server_port;
        proxy_set_header Connection "";
        proxy_buffering off;
        proxy_read_timeout 120s;
        proxy_send_timeout 120s;
    }
}
EOF
}

wait_for_local_readyz() {
  local host_port="$1"
  local ready_url="http://127.0.0.1:${host_port}/api/readyz"
  local health_url="http://127.0.0.1:${host_port}/api/healthz"
  log "Waiting for application readiness on 127.0.0.1:${host_port} ..."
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
  log "Installing Ubuntu prerequisites (Docker, Nginx, Certbot SSL, OpenSSL)..."
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq ca-certificates curl git openssl nginx certbot python3-certbot-nginx >/dev/null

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

  PUBLIC_IP="$(detect_public_ip)"
  EXISTING_DOMAIN="$(read_env_var DOMAIN "$ENV_FILE")"
  EXISTING_URL="$(read_env_var APP_URL "$ENV_FILE")"
  if [ -z "$EXISTING_DOMAIN" ] && [ -n "$EXISTING_URL" ] && [ "$EXISTING_URL" != "http://localhost:3000" ]; then
    EXISTING_DOMAIN="$(normalize_domain "$EXISTING_URL")"
  fi

  EXISTING_PORT="$(read_env_var HOST_PORT "$ENV_FILE")"
  EXISTING_USER="$(read_env_var ADMIN_BOOTSTRAP_USERNAME "$ENV_FILE")"
  EXISTING_EMAIL="$(read_env_var ADMIN_BOOTSTRAP_EMAIL "$ENV_FILE")"
  EXISTING_SECRET="$(read_env_var SESSION_SECRET "$ENV_FILE")"
  EXISTING_REDIS="$(read_env_var REDIS_PASSWORD "$ENV_FILE")"
  EXISTING_PASS="$(read_env_var ADMIN_BOOTSTRAP_PASSWORD "$ENV_FILE")"

  INCLUDE_WWW="false"
  if [ "$NON_INTERACTIVE" = "false" ] && [ -r /dev/tty ]; then
    printf '\n' >/dev/tty
    log "Configure your domain, SSL email, and Admin account:"
    DOMAIN_RAW="$(ask_tty "1) Domain Name pointed to this server (${PUBLIC_IP}), e.g. portfolio.example.com" "$EXISTING_DOMAIN")"
    DOMAIN_VAL="$(normalize_domain "$DOMAIN_RAW")"
    if ! validate_domain "$DOMAIN_VAL"; then
      fail "A valid domain name (e.g. portfolio.example.com) is required for Nginx & SSL setup."
    fi

    case "$DOMAIN_VAL" in
      www.*) ;;
      *)
        WWW_REPLY="$(ask_tty "2) Also configure www.${DOMAIN_VAL} in Nginx & SSL? (y/N)" "N")"
        case "$WWW_REPLY" in
          [Yy]*) INCLUDE_WWW="true" ;;
        esac
        ;;
    esac

    ADMIN_EMAIL_IN="$(ask_tty "3) Email (used for Let's Encrypt SSL + Admin)" "${EXISTING_EMAIL:-miladalefbusiness@gmail.com}")"
    ADMIN_USER_IN="$(ask_tty "4) Admin Username" "${EXISTING_USER:-admin}")"
    ADMIN_PASS_IN="$EXISTING_PASS"
    if [ -z "$EXISTING_PASS" ]; then
      ADMIN_PASS_IN="$(ask_secret_tty "5) Initial Admin Password (min 12 chars, or press Enter to set via /admin/login web UI)")"
      if [ -n "$ADMIN_PASS_IN" ] && [ "${#ADMIN_PASS_IN}" -lt 12 ]; then
        fail "Admin password must be at least 12 characters (or leave empty to set on /admin/login)."
      fi
    fi
  else
    DOMAIN_VAL="$(normalize_domain "$EXISTING_DOMAIN")"
    if ! validate_domain "$DOMAIN_VAL"; then
      fail "DOMAIN (or https:// APP_URL) must be set to a valid domain in $ENV_FILE before --non-interactive install."
    fi
    ADMIN_EMAIL_IN="${EXISTING_EMAIL:-miladalefbusiness@gmail.com}"
    ADMIN_USER_IN="${EXISTING_USER:-admin}"
    ADMIN_PASS_IN="$EXISTING_PASS"
  fi

  # Pick internal loopback port (bound strictly to 127.0.0.1, never exposed publicly)
  if [ -n "$EXISTING_PORT" ]; then
    HOST_PORT_VAL="$EXISTING_PORT"
  else
    HOST_PORT_VAL="$(pick_loopback_port 3000)"
  fi

  APP_URL_VAL="https://${DOMAIN_VAL}"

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
  upsert_env_var "HOST_PORT" "$HOST_PORT_VAL" "$ENV_FILE"
  upsert_env_var "DOMAIN" "$DOMAIN_VAL" "$ENV_FILE"
  upsert_env_var "APP_URL" "$APP_URL_VAL" "$ENV_FILE"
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
  upsert_env_var "DOCKER_BUILD_NETWORK" "host" "$ENV_FILE"

  EXISTING_MIRROR="$(read_env_var APT_MIRROR "$ENV_FILE")"
  if [ -z "$EXISTING_MIRROR" ]; then
    DETECTED_MIRROR="$(detect_apt_mirror)"
    if [ -n "$DETECTED_MIRROR" ]; then
      log "deb.debian.org HTTP slow/unreachable; using mirror ${DETECTED_MIRROR} for Docker build."
      upsert_env_var "APT_MIRROR" "$DETECTED_MIRROR" "$ENV_FILE"
    fi
  fi

  log "Validating docker-compose.yml and starting containers (bound to 127.0.0.1:${HOST_PORT_VAL})..."
  docker compose --env-file "$ENV_FILE" config --quiet
  docker compose --env-file "$ENV_FILE" pull redis >/dev/null 2>&1 || true
  docker compose --env-file "$ENV_FILE" up -d --build --remove-orphans

  wait_for_local_readyz "$HOST_PORT_VAL"

  # Ensure firewall allows HTTP/HTTPS when UFW is enabled
  if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -q "Status: active"; then
    log "Opening ports 80 & 443 in UFW firewall..."
    ufw allow 80/tcp >/dev/null || true
    ufw allow 443/tcp >/dev/null || true
  fi

  SERVER_NAMES="$DOMAIN_VAL"
  CERTBOT_DOMAINS=(-d "$DOMAIN_VAL")
  if [ "$INCLUDE_WWW" = "true" ]; then
    SERVER_NAMES="${DOMAIN_VAL} www.${DOMAIN_VAL}"
    CERTBOT_DOMAINS+=(-d "www.${DOMAIN_VAL}")
  fi

  NGINX_AVAIL="/etc/nginx/sites-available/${DOMAIN_VAL}.conf"
  NGINX_ENABLED="/etc/nginx/sites-enabled/${DOMAIN_VAL}.conf"

  if [ -f "/etc/letsencrypt/live/${DOMAIN_VAL}/fullchain.pem" ] && [ -f "$NGINX_AVAIL" ]; then
    log "Existing SSL & Nginx config detected for ${DOMAIN_VAL}; reloading Nginx..."
    ln -sf "$NGINX_AVAIL" "$NGINX_ENABLED"
    nginx -t
    systemctl enable --now nginx
    systemctl reload nginx
    SSL_STATUS="active (https://${DOMAIN_VAL})"
  else
    log "Configuring Nginx reverse proxy for ${SERVER_NAMES} -> 127.0.0.1:${HOST_PORT_VAL}..."
    write_nginx_http_config "$NGINX_AVAIL" "$SERVER_NAMES" "$HOST_PORT_VAL"
    ln -sf "$NGINX_AVAIL" "$NGINX_ENABLED"
    rm -f /etc/nginx/sites-enabled/default
    nginx -t
    systemctl enable --now nginx
    systemctl reload nginx

    log "Requesting Let's Encrypt SSL certificate via Certbot..."
    if certbot --nginx "${CERTBOT_DOMAINS[@]}" \
      --non-interactive \
      --agree-tos \
      --email "$ADMIN_EMAIL_IN" \
      --redirect; then
      systemctl enable --now certbot.timer >/dev/null 2>&1 || true
      SSL_STATUS="active (https://${DOMAIN_VAL})"
      log "Verifying live HTTPS endpoint at https://${DOMAIN_VAL}/api/readyz ..."
      curl -fsS --max-time 10 "https://${DOMAIN_VAL}/api/readyz" >/dev/null 2>&1 || warn "HTTPS readyz probe returned non-200; check DNS propagation if just updated."
    else
      SSL_STATUS="pending DNS (HTTP ready; run certbot once DNS A record points to ${PUBLIC_IP})"
      warn "Certbot could not issue SSL yet — ensure DNS A record for ${DOMAIN_VAL} points to ${PUBLIC_IP}."
      warn "Then run: sudo certbot --nginx -d ${DOMAIN_VAL} --non-interactive --agree-tos -m ${ADMIN_EMAIL_IN} --redirect"
    fi
  fi

  printf '\n=============================================================================\n'
  printf ' Deployment Complete — Portfolio & Lightweight CMS is LIVE\n'
  printf '=============================================================================\n'
  printf ' Domain URL   : https://%s\n' "$DOMAIN_VAL"
  printf ' Admin Login  : https://%s/admin/login\n' "$DOMAIN_VAL"
  printf ' Nginx Config : %s\n' "$NGINX_AVAIL"
  printf ' SSL Status   : %s\n' "$SSL_STATUS"
  printf ' Loopback     : 127.0.0.1:%s (private; NOT exposed on public IP)\n' "$HOST_PORT_VAL"
  printf ' Env File     : %s\n' "$ENV_FILE"
  printf ' Update Cmd   : sudo bash %s/scripts/ubuntu.sh update\n' "$APP_DIR"
  printf '=============================================================================\n\n'
else
  [ -f "$ENV_FILE" ] || fail "$ENV_FILE not found. Run 'sudo bash scripts/ubuntu.sh' first."
  command -v docker >/dev/null 2>&1 || fail "Docker must be installed first."
  docker compose version >/dev/null 2>&1 || fail "Docker Compose v2 plugin is required."
  remove_env_var "COMPOSE_FILE" "$ENV_FILE"

  if [ -z "$TARGET_BRANCH" ]; then
    TARGET_BRANCH="$(run_git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "main")"
    if [ "$TARGET_BRANCH" = "HEAD" ] || [ -z "$TARGET_BRANCH" ]; then
      TARGET_BRANCH="main"
    fi
  fi

  upsert_env_var "DOCKER_BUILD_NETWORK" "host" "$ENV_FILE"

  HOST_PORT_VAL="$(read_env_var HOST_PORT "$ENV_FILE")"
  HOST_PORT_VAL="${HOST_PORT_VAL:-3000}"
  DOMAIN_VAL="$(read_env_var DOMAIN "$ENV_FILE")"

  if docker compose --env-file "$ENV_FILE" ps --status running --services 2>/dev/null | grep -qx 'app'; then
    log "Taking pre-update WAL SQLite + media backup..."
    docker compose --env-file "$ENV_FILE" exec -T app ./scripts/backup.sh || warn "Backup returned non-zero; continuing update."
  fi

  log "Pulling latest code from origin/${TARGET_BRANCH}..."
  run_git fetch origin "$TARGET_BRANCH"
  run_git checkout "$TARGET_BRANCH"
  run_git pull --ff-only origin "$TARGET_BRANCH"

  log "Rebuilding unified docker-compose.yml stack (keeping .env, volumes & SSL certs)..."
  docker compose --env-file "$ENV_FILE" up -d --build --remove-orphans
  docker image prune -f >/dev/null 2>&1 || true

  wait_for_local_readyz "$HOST_PORT_VAL"
  if command -v nginx >/dev/null 2>&1; then
    nginx -t >/dev/null 2>&1 && systemctl reload nginx || true
  fi

  COMMIT_SHA="$(run_git rev-parse --short HEAD 2>/dev/null || echo "unknown")"
  log "Updated cleanly on '${TARGET_BRANCH}' (${COMMIT_SHA}) — ${HEALTH_JSON}"
  if [ -n "$DOMAIN_VAL" ]; then
    log "Site URL: https://${DOMAIN_VAL}"
  fi
fi
