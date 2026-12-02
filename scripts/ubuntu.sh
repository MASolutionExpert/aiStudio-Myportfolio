#!/usr/bin/env bash
# portfolio-deploy-version: 0.4.2
# =============================================================================
# Portfolio Deploy Tool — Interactive Installer, Updater & Operations Console
#
# Designed for Private GitHub Repositories (`MASolutionExpert/aiStudio-Myportfolio`)
# on Ubuntu 22.04 / 24.04 LTS (`Dockerfile` + `docker-compose.yml` + Nginx + SSL).
#
# Usage:
#   Interactive Console (Menu):  sudo bash scripts/ubuntu.sh   (or: portfolio-deploy)
#   Direct Guided Install:       sudo bash scripts/ubuntu.sh install
#   Non-Interactive Install:     sudo bash scripts/ubuntu.sh install --non-interactive
#   Direct Update from GitHub:   sudo bash scripts/ubuntu.sh update [--branch main|develop]
#   Version / Help:              portfolio-deploy --version | --help
# =============================================================================
set -euo pipefail

# -----------------------------------------------------------------------------
# Constants & Styling (Cherry Accent Palette)
# -----------------------------------------------------------------------------
REPO_OWNER="MASolutionExpert"
REPO_NAME="aiStudio-Myportfolio"
REPO_SSH_URL="git@github.com:${REPO_OWNER}/${REPO_NAME}.git"
REPO_HTTPS_URL="https://github.com/${REPO_OWNER}/${REPO_NAME}.git"
DEFAULT_INSTALL_DIR="/opt/portfolio"
GLOBAL_COMMAND_PATH="/usr/local/bin/portfolio-deploy"
DEPLOY_CONFIG_FILE="/etc/portfolio-deploy.conf"
LOG_FILE="/var/log/portfolio-deploy.log"
LOG_LINES="80"

C_RESET=$'\033[0m'
C_BOLD=$'\033[1m'
C_DIM=$'\033[2m'
C_CHERRY=$'\033[1;38;2;216;90;120m'
C_CRIMSON=$'\033[1;38;2;179;38;74m'
C_GREEN=$'\033[1;32m'
C_YELLOW=$'\033[1;33m'
C_RED=$'\033[1;31m'
C_CYAN=$'\033[1;36m'
C_MUTED=$'\033[0;37m'

MODE="menu"
NON_INTERACTIVE="false"
TARGET_BRANCH=""
PROMPT_FD=0
PROMPT_FD_OUT=1
SKIP_CLEAR_ON_EXIT="0"
APP_DIR=""
ENV_FILE=""
HEALTH_JSON="{}"
SCRIPT_VERSION="0.4.2"
TEMP_CLEANUP_FILES=()

cleanup_temp_files() {
  local f=""
  for f in "${TEMP_CLEANUP_FILES[@]:-}"; do
    if [ -n "$f" ] && [ -e "$f" ]; then
      rm -rf "$f" 2>/dev/null || true
    fi
  done
}

handle_exit() {
  cleanup_temp_files
}

handle_interrupt() {
  cleanup_temp_files
  printf '\n%s[portfolio-deploy] Interrupted.%s\n' "$C_YELLOW" "$C_RESET" >&2
  exit 130
}

trap 'handle_exit' EXIT
trap 'handle_interrupt' INT TERM

# -----------------------------------------------------------------------------
# Version & Path Discovery
# -----------------------------------------------------------------------------
resolve_self_path() {
  local src="${BASH_SOURCE[0]:-$0}"
  if [ -z "$src" ]; then
    return 1
  fi
  if [ "${src#/}" = "$src" ]; then
    src="$(pwd)/$src"
  fi
  if [ -f "$src" ]; then
    printf '%s' "$src"
    return 0
  fi
  return 1
}

SELF_SCRIPT_PATH="$(resolve_self_path 2>/dev/null || true)"

is_valid_app_dir() {
  local dir="$1"
  [ -n "$dir" ] && [ -f "$dir/docker-compose.yml" ] && [ -f "$dir/Dockerfile" ]
}

read_pkg_version() {
  local dir="$1"
  [ -f "$dir/package.json" ] || return 1
  sed -n 's/^[[:space:]]*"version":[[:space:]]*"\([^"]*\)".*/\1/p' "$dir/package.json" | head -n 1
}

read_header_version() {
  local file="$1"
  [ -f "$file" ] || return 1
  grep -E '^# portfolio-deploy-version:' "$file" | head -n 1 | cut -d':' -f2- | xargs 2>/dev/null || true
}

resolve_app_dir() {
  if is_valid_app_dir "$(pwd)"; then
    APP_DIR="$(pwd)"
  elif [ -n "$SELF_SCRIPT_PATH" ]; then
    local candidate_parent=""
    candidate_parent="$(cd -- "$(dirname -- "$SELF_SCRIPT_PATH")/.." 2>/dev/null && pwd -P || true)"
    if is_valid_app_dir "$candidate_parent"; then
      APP_DIR="$candidate_parent"
    fi
  fi

  if [ -z "$APP_DIR" ] && [ -f "$DEPLOY_CONFIG_FILE" ]; then
    local saved_dir=""
    saved_dir="$(awk -F'=' '/^PORTFOLIO_APP_DIR=/{sub("^PORTFOLIO_APP_DIR=",""); print; exit}' "$DEPLOY_CONFIG_FILE" | tr -d '\r"'\''')"
    if is_valid_app_dir "$saved_dir"; then
      APP_DIR="$saved_dir"
    fi
  fi

  if [ -z "$APP_DIR" ] && is_valid_app_dir "$DEFAULT_INSTALL_DIR"; then
    APP_DIR="$DEFAULT_INSTALL_DIR"
  fi

  if [ -n "$APP_DIR" ]; then
    ENV_FILE="${APP_DIR}/.env"
    local pkg_ver=""
    pkg_ver="$(read_pkg_version "$APP_DIR" 2>/dev/null || true)"
    if [ -n "$pkg_ver" ]; then
      SCRIPT_VERSION="$pkg_ver"
    fi
  else
    local hdr_ver=""
    hdr_ver="$(read_header_version "$SELF_SCRIPT_PATH" 2>/dev/null || true)"
    [ -n "$hdr_ver" ] && SCRIPT_VERSION="$hdr_ver"
  fi
}

save_deploy_config() {
  [ -n "$APP_DIR" ] || return 0
  local tmp_cfg=""
  tmp_cfg="$(mktemp)"
  cat > "$tmp_cfg" <<EOF
PORTFOLIO_APP_DIR=${APP_DIR}
EOF
  run_as_root install -m 600 "$tmp_cfg" "$DEPLOY_CONFIG_FILE" 2>/dev/null || true
  rm -f "$tmp_cfg"
}

# -----------------------------------------------------------------------------
# Logging & Output Helpers
# -----------------------------------------------------------------------------
ensure_log_file() {
  local log_dir=""
  log_dir="$(dirname "$LOG_FILE")"
  if [ ! -d "$log_dir" ]; then
    run_as_root mkdir -p "$log_dir" 2>/dev/null || true
  fi
  if [ ! -f "$LOG_FILE" ]; then
    run_as_root touch "$LOG_FILE" 2>/dev/null || true
    run_as_root chmod 640 "$LOG_FILE" 2>/dev/null || true
  fi
}

append_log_line() {
  local level="$1"
  local msg="$2"
  local ts=""
  ts="$(date '+%Y-%m-%d %H:%M:%S')"
  if [ -w "$LOG_FILE" ] 2>/dev/null; then
    printf '[%s] [%s] %s\n' "$ts" "$level" "$msg" >> "$LOG_FILE" 2>/dev/null || true
  elif [ -n "${SUDO:-}" ] && [ -d "$(dirname "$LOG_FILE")" ]; then
    printf '[%s] [%s] %s\n' "$ts" "$level" "$msg" | $SUDO tee -a "$LOG_FILE" >/dev/null 2>&1 || true
  fi
}

append_file_to_log() {
  local src="$1"
  [ -f "$src" ] || return 0
  if [ -w "$LOG_FILE" ] 2>/dev/null; then
    cat "$src" >> "$LOG_FILE" 2>/dev/null || true
  elif [ -n "${SUDO:-}" ] && [ -d "$(dirname "$LOG_FILE")" ]; then
    $SUDO tee -a "$LOG_FILE" < "$src" >/dev/null 2>&1 || true
  fi
}

log() {
  printf '%s[portfolio]%s %s\n' "$C_CHERRY" "$C_RESET" "$*"
  append_log_line "INFO" "$*"
}

ok() {
  printf '%s[ok]%s %s\n' "$C_GREEN" "$C_RESET" "$*"
  append_log_line "OK" "$*"
}

warn() {
  printf '%s[warn]%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2
  append_log_line "WARN" "$*"
}

err() {
  printf '%s[error]%s %s\n' "$C_RED" "$C_RESET" "$*" >&2
  append_log_line "ERROR" "$*"
}

fail() {
  err "$*"
  exit 1
}

# -----------------------------------------------------------------------------
# Privilege & User Helpers
# -----------------------------------------------------------------------------
SUDO=""
ensure_sudo() {
  if [ "$(id -u)" -eq 0 ]; then
    SUDO=""
    return 0
  fi
  if ! command -v sudo >/dev/null 2>&1; then
    fail "Please run as root or install sudo."
  fi
  if ! sudo -n true 2>/dev/null; then
    printf '%s[portfolio]%s Administrator privileges are required (sudo).\n' "$C_CHERRY" "$C_RESET"
    sudo -v || fail "sudo authentication failed."
  fi
  SUDO="sudo"
}

run_as_root() {
  if [ "$(id -u)" -eq 0 ]; then
    "$@"
  else
    sudo "$@"
  fi
}

get_invoking_user() {
  if [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != "root" ] && id "$SUDO_USER" >/dev/null 2>&1; then
    printf '%s' "$SUDO_USER"
    return 0
  fi
  local who=""
  who="$(id -un 2>/dev/null || echo "root")"
  printf '%s' "$who"
}

get_user_home() {
  local usr="$1"
  local h=""
  h="$(getent passwd "$usr" 2>/dev/null | cut -d: -f6 || true)"
  if [ -z "$h" ]; then
    if [ "$usr" = "root" ]; then
      h="/root"
    else
      h="/home/$usr"
    fi
  fi
  printf '%s' "$h"
}

run_as_user() {
  local target_user="$1"
  shift
  local cur_user=""
  cur_user="$(id -un 2>/dev/null || echo "root")"
  if [ "$cur_user" = "$target_user" ]; then
    "$@"
  elif [ "$(id -u)" -eq 0 ] && command -v runuser >/dev/null 2>&1; then
    runuser -u "$target_user" -- "$@"
  elif command -v sudo >/dev/null 2>&1; then
    sudo -u "$target_user" "$@"
  else
    "$@"
  fi
}

run_git() {
  [ -n "$APP_DIR" ] || fail "APP_DIR is not set."
  local repo_owner=""
  repo_owner="$(stat -c '%U' "$APP_DIR" 2>/dev/null || echo "root")"
  if id "$repo_owner" >/dev/null 2>&1; then
    run_as_user "$repo_owner" git -c safe.directory="$APP_DIR" -C "$APP_DIR" "$@"
  else
    git -c safe.directory="$APP_DIR" -C "$APP_DIR" "$@"
  fi
}

# -----------------------------------------------------------------------------
# Interactive TTY Input & Sanitization (Songbird-grade resilience)
# -----------------------------------------------------------------------------
init_prompt_io() {
  if [ "$NON_INTERACTIVE" = "true" ]; then
    return 0
  fi
  if [ -r /dev/tty ] && [ -w /dev/tty ]; then
    exec 3</dev/tty
    exec 4>/dev/tty
    PROMPT_FD=3
    PROMPT_FD_OUT=4
    return 0
  fi
  if [ -t 0 ]; then
    PROMPT_FD=0
    PROMPT_FD_OUT=1
    return 0
  fi
  if [ "$MODE" = "menu" ]; then
    fail "No interactive TTY detected. Use --non-interactive with ./.env or run in an interactive terminal."
  fi
}

sanitize_input() {
  local val="$1"
  val="$(printf '%s' "$val" | tr -d '\r')"
  val="${val#"${val%%[![:space:]]*}"}"
  val="${val%"${val##*[![:space:]]}"}"
  while [ "${#val}" -ge 2 ]; do
    local first="${val:0:1}"
    local last="${val: -1}"
    if { [ "$first" = '"' ] && [ "$last" = '"' ]; } || { [ "$first" = "'" ] && [ "$last" = "'" ]; }; then
      val="${val:1:${#val}-2}"
    else
      break
    fi
  done
  val="${val#"${val%%[![:space:]]*}"}"
  val="${val%"${val##*[![:space:]]}"}"
  printf '%s' "$val"
}

prompt_read() {
  local prompt_text="$1"
  local __out_var="$2"
  local raw=""
  printf '%s' "$prompt_text" >&"$PROMPT_FD_OUT"
  if ! IFS= read -r -u "$PROMPT_FD" raw; then
    raw=""
  fi
  printf -v "$__out_var" '%s' "$raw"
}

ask_tty() {
  local prompt="$1"
  local default_val="${2:-}"
  local raw=""
  if [ "$NON_INTERACTIVE" = "true" ]; then
    printf '%s' "$default_val"
    return 0
  fi
  if [ -n "$default_val" ]; then
    printf '%s [%s]: ' "$prompt" "$default_val" >&"$PROMPT_FD_OUT"
  else
    printf '%s: ' "$prompt" >&"$PROMPT_FD_OUT"
  fi
  IFS= read -r -u "$PROMPT_FD" raw || raw=""
  raw="$(sanitize_input "$raw")"
  printf '%s' "${raw:-$default_val}"
}

ask_secret_tty() {
  local prompt="$1"
  local raw=""
  if [ "$NON_INTERACTIVE" = "true" ]; then
    printf ''
    return 0
  fi
  printf '%s: ' "$prompt" >&"$PROMPT_FD_OUT"
  IFS= read -rs -u "$PROMPT_FD" raw || raw=""
  printf '\n' >&"$PROMPT_FD_OUT"
  raw="$(printf '%s' "$raw" | tr -d '\r\n')"
  printf '%s' "$raw"
}

prompt_yes_no() {
  local question="$1"
  local default_ans="${2:-no}" # yes | no
  local suffix="[y/N]"
  [ "$default_ans" = "yes" ] && suffix="[Y/n]"
  local ans=""
  while true; do
    prompt_read "${question} ${suffix}: " ans
    ans="$(sanitize_input "$ans" | tr '[:upper:]' '[:lower:]')"
    if [ -z "$ans" ]; then
      printf '%s' "$default_ans"
      return 0
    fi
    case "$ans" in
      y|yes) printf 'yes'; return 0 ;;
      n|no)  printf 'no';  return 0 ;;
      *) printf 'Please enter yes or no.\n' >&"$PROMPT_FD_OUT" ;;
    esac
  done
}

press_enter() {
  if [ "$NON_INTERACTIVE" = "true" ]; then
    return 0
  fi
  local _dummy=""
  printf '\n%sPress Enter to continue...%s' "$C_DIM" "$C_RESET" >&"$PROMPT_FD_OUT"
  IFS= read -r -u "$PROMPT_FD" _dummy || true
}

run_menu_action() {
  local fn="$1"
  shift || true
  local rc=0
  set +e
  "$fn" "$@"
  rc=$?
  set -e
  if [ "$rc" -ne 0 ]; then
    warn "Action finished with exit code ${rc}. Check ${LOG_FILE} for details."
    press_enter
  fi
  return 0
}

run_logged() {
  local desc="$1"
  shift
  log "$desc"
  append_log_line "CMD" "$*"
  local tmp_out=""
  tmp_out="$(mktemp)"
  TEMP_CLEANUP_FILES+=("$tmp_out")
  if "$@" >"$tmp_out" 2>&1; then
    append_file_to_log "$tmp_out"
    rm -f "$tmp_out"
    return 0
  else
    local rc=$?
    append_file_to_log "$tmp_out"
    err "Command failed (exit ${rc}). Last 25 log lines:"
    tail -n 25 "$tmp_out" >&2 || true
    rm -f "$tmp_out"
    return "$rc"
  fi
}

# -----------------------------------------------------------------------------
# Global Command Installer (`portfolio-deploy`)
# -----------------------------------------------------------------------------
install_global_command_from_file() {
  local source_file="$1"
  [ -n "$source_file" ] && [ -f "$source_file" ] || return 1
  local tmp_bin=""
  tmp_bin="$(mktemp)"
  cp "$source_file" "$tmp_bin" || { rm -f "$tmp_bin"; return 1; }

  local ver="$SCRIPT_VERSION"
  if [ -n "$APP_DIR" ]; then
    local pv=""
    pv="$(read_pkg_version "$APP_DIR" 2>/dev/null || true)"
    [ -n "$pv" ] && ver="$pv"
  fi
  sed -i "s|^# portfolio-deploy-version:.*|# portfolio-deploy-version: ${ver}|" "$tmp_bin" 2>/dev/null || true

  run_as_root install -m 755 "$tmp_bin" "$GLOBAL_COMMAND_PATH" || { rm -f "$tmp_bin"; return 1; }
  rm -f "$tmp_bin"
  save_deploy_config
  return 0
}

ensure_global_command_synced() {
  local source_script=""
  if [ -n "$APP_DIR" ] && [ -f "$APP_DIR/scripts/ubuntu.sh" ]; then
    source_script="$APP_DIR/scripts/ubuntu.sh"
  elif [ -n "$SELF_SCRIPT_PATH" ] && [ -f "$SELF_SCRIPT_PATH" ]; then
    source_script="$SELF_SCRIPT_PATH"
  fi
  [ -n "$source_script" ] || return 0

  if [ ! -x "$GLOBAL_COMMAND_PATH" ]; then
    install_global_command_from_file "$source_script" && ok "Global command installed: portfolio-deploy"
    return 0
  fi

  local installed_ver=""
  installed_ver="$(read_header_version "$GLOBAL_COMMAND_PATH" 2>/dev/null || echo "0.0.0")"
  local source_hash="" global_hash=""
  source_hash="$(sha256sum "$source_script" 2>/dev/null | awk '{print $1}' || true)"
  global_hash="$(sha256sum "$GLOBAL_COMMAND_PATH" 2>/dev/null | awk '{print $1}' || true)"

  if [ "$installed_ver" != "$SCRIPT_VERSION" ] || { [ -n "$source_hash" ] && [ "$source_hash" != "$global_hash" ]; }; then
    install_global_command_from_file "$source_script" >/dev/null 2>&1 || true
  fi
}

# -----------------------------------------------------------------------------
# .env & Domain Utilities
# -----------------------------------------------------------------------------
read_env_var() {
  local key="$1"
  local file="${2:-$ENV_FILE}"
  [ -n "$file" ] && [ -f "$file" ] || return 0
  local raw=""
  raw="$(awk -v k="$key" '
    BEGIN { FS="=" }
    $0 ~ "^" k "=" {
      sub("^" k "=", "", $0)
      val = $0
    }
    END { print val }
  ' "$file" | tr -d '\r')"
  if [ "${#raw}" -ge 2 ]; then
    local first="${raw:0:1}" last="${raw: -1}"
    if { [ "$first" = '"' ] && [ "$last" = '"' ]; } || { [ "$first" = "'" ] && [ "$last" = "'" ]; }; then
      raw="${raw:1:${#raw}-2}"
    fi
  fi
  printf '%s' "$raw"
}

upsert_env_var() {
  local key="$1"
  local value="$2"
  local file="${3:-$ENV_FILE}"
  [ -n "$file" ] || fail "ENV_FILE is not resolved."
  local clean_val=""
  clean_val="$(printf '%s' "$value" | tr -d '\r\n')"
  local tmp_file=""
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
  local file="${2:-$ENV_FILE}"
  [ -n "$file" ] && [ -f "$file" ] || return 0
  local tmp_file=""
  tmp_file="$(mktemp)"
  awk -v k="$key" '$0 ~ "^" k "=" { next } { print }' "$file" > "$tmp_file"
  mv "$tmp_file" "$file"
  chmod 600 "$file"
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
  [ "$dom" != "localhost" ] || return 1
  printf '%s' "$dom" | grep -Eq '^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?(\.[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?)+$'
}

detect_public_ip() {
  local ip=""
  ip="$(curl -4fsS --max-time 4 https://api.ipify.org 2>/dev/null || true)"
  if [ -z "$ip" ] && command -v hostname >/dev/null 2>&1; then
    ip="$(hostname -I 2>/dev/null | awk '{print $1}' || true)"
  fi
  printf '%s' "${ip:-YOUR_SERVER_IP}"
}

check_domain_dns_matches_ip() {
  local dom="$1"
  local pub_ip="$2"
  local resolved=""
  resolved="$(getent ahostsv4 "$dom" 2>/dev/null | awk 'NR==1{print $1}' || true)"
  if [ -z "$resolved" ] && command -v dig >/dev/null 2>&1; then
    resolved="$(dig +short A "$dom" 2>/dev/null | head -n 1 || true)"
  fi
  if [ -z "$resolved" ]; then
    printf 'unresolved'
  elif [ "$resolved" = "$pub_ip" ]; then
    printf 'matched'
  else
    printf 'mismatch:%s' "$resolved"
  fi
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

# -----------------------------------------------------------------------------
# System Prerequisites, Anti-Hang APT & Swap Resilience
# -----------------------------------------------------------------------------
run_apt_get() {
  DEBIAN_FRONTEND=noninteractive run_as_root apt-get \
    -o DPkg::Lock::Timeout=60 \
    -o Acquire::ForceIPv4=true \
    -o Acquire::Retries=3 \
    -o Acquire::http::Timeout=20 \
    -o Acquire::https::Timeout=20 \
    "$@"
}

ensure_swap_if_low_ram() {
  local mem_kb swap_kb total_mb needed_mb swap_mb
  mem_kb="$(awk '/MemTotal:/ {print $2}' /proc/meminfo 2>/dev/null || echo 0)"
  swap_kb="$(awk '/SwapTotal:/ {print $2}' /proc/meminfo 2>/dev/null || echo 0)"
  total_mb=$(( (mem_kb + swap_kb) / 1024 ))

  if [ "$total_mb" -ge 2560 ]; then
    return 0
  fi

  # Size the swapfile dynamically: enough to reach ~2.5 GB RAM+Swap, minimum 2 GB, capped at 8 GB.
  needed_mb=$(( 2560 - total_mb ))
  swap_mb=$(( needed_mb > 2048 ? 2048 : needed_mb ))
  if [ "$swap_mb" -gt 8192 ]; then
    swap_mb=8192
  fi

  warn "Low memory detected (${total_mb} MB RAM+Swap). Next.js Docker build can stall or OOM below 2.5 GB."
  local create_swap="yes"
  if [ "$NON_INTERACTIVE" = "false" ]; then
    create_swap="$(prompt_yes_no "Create a ${swap_mb} MB /swapfile now to prevent Docker build freezes?" "yes")"
  fi
  if [ "$create_swap" != "yes" ]; then
    return 0
  fi

  if [ -f /swapfile ]; then
    run_as_root swapon /swapfile 2>/dev/null || true
    return 0
  fi

  log "Creating ${swap_mb} MB swapfile at /swapfile..."
  if ! run_as_root fallocate -l "${swap_mb}M" /swapfile 2>/dev/null; then
    run_as_root dd if=/dev/zero of=/swapfile bs=1M count="$swap_mb" status=none
  fi
  run_as_root chmod 600 /swapfile
  run_as_root mkswap /swapfile >/dev/null
  run_as_root swapon /swapfile
  if ! grep -q '^/swapfile ' /etc/fstab 2>/dev/null; then
    printf '/swapfile none swap sw 0 0\n' | run_as_root tee -a /etc/fstab >/dev/null
  fi
  ok "${swap_mb} MB swap activated."
}

install_host_prerequisites() {
  log "Checking Ubuntu system packages (curl, git, openssl, nginx, certbot, docker)..."
  run_logged "Updating apt package index (IPv4 enforced)" run_apt_get update -qq
  run_logged "Installing system dependencies" \
    run_apt_get install -y -qq ca-certificates curl git openssl nginx certbot python3-certbot-nginx ufw sqlite3

  if ! command -v docker >/dev/null 2>&1; then
    log "Installing Docker Engine & Compose v2 from the official Docker apt repository..."
    local docker_keyring="/etc/apt/keyrings/docker.asc"
    local docker_arch docker_codename
    docker_arch="$(dpkg --print-architecture 2>/dev/null || echo amd64)"
    docker_codename="$(awk -F= '/^VERSION_CODENAME=/ {gsub(/"/, "", $2); print $2}' /etc/os-release 2>/dev/null || true)"
    [ -n "$docker_codename" ] || docker_codename="noble"
    if ! run_as_root install -d -m 0755 /etc/apt/keyrings; then
      fail "Could not create /etc/apt/keyrings."
    fi
    if ! run_as_root curl -4fsSL --max-time 30 https://download.docker.com/linux/ubuntu/gpg -o "$docker_keyring"; then
      fail "Failed to download the Docker apt signing key from download.docker.com."
    fi
    run_as_root chmod 0644 "$docker_keyring"
    if ! printf 'deb [arch=%s signed-by=%s] https://download.docker.com/linux/ubuntu %s stable\n' \
        "$docker_arch" "$docker_keyring" "$docker_codename" | run_as_root tee /etc/apt/sources.list.d/docker.list >/dev/null; then
      fail "Failed to write /etc/apt/sources.list.d/docker.list."
    fi
    if run_logged "Updating apt package index (with Docker repo)" run_apt_get update -qq; then
      run_logged "Installing docker-ce, docker-ce-cli, containerd.io, buildx & compose plugins" \
        run_apt_get install -y -qq docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
    else
      warn "apt with the Docker repo failed; falling back to the get.docker.com convenience installer."
      local docker_tmp=""
      docker_tmp="$(mktemp)"
      TEMP_CLEANUP_FILES+=("$docker_tmp")
      if ! curl -4fsSL --max-time 30 https://get.docker.com -o "$docker_tmp"; then
        rm -f "$docker_tmp"
        fail "get.docker.com is unreachable too — install Docker manually and re-run."
      fi
      run_logged "Running official Docker installer (fallback)" run_as_root sh "$docker_tmp"
      rm -f "$docker_tmp"
    fi
    run_as_root systemctl enable --now docker
  elif ! run_as_root systemctl is-active --quiet docker 2>/dev/null; then
    run_as_root systemctl start docker || true
  fi

  if ! docker compose version >/dev/null 2>&1; then
    run_logged "Installing docker-compose-plugin" run_apt_get install -y -qq docker-compose-plugin
  fi
}

# -----------------------------------------------------------------------------
# Private GitHub Repository Clone Assistant
# -----------------------------------------------------------------------------
clone_private_repo_wizard() {
  printf '\n%sPrivate GitHub Repository Setup%s\n' "$C_CHERRY" "$C_RESET" >&"$PROMPT_FD_OUT"
  printf 'Repository: %s%s/%s%s\n\n' "$C_BOLD" "$REPO_OWNER" "$REPO_NAME" "$C_RESET" >&"$PROMPT_FD_OUT"

  local target_dir=""
  target_dir="$(ask_tty "Target installation directory" "$DEFAULT_INSTALL_DIR")"
  target_dir="${target_dir%/}"
  [ -n "$target_dir" ] || target_dir="$DEFAULT_INSTALL_DIR"

  if is_valid_app_dir "$target_dir"; then
    log "Existing repository found at ${target_dir}."
    APP_DIR="$target_dir"
    ENV_FILE="${APP_DIR}/.env"
    save_deploy_config
    return 0
  fi

  local branch=""
  printf '\nSelect Git branch to deploy:\n' >&"$PROMPT_FD_OUT"
  printf '  1) main    (Stable Production — Recommended)\n' >&"$PROMPT_FD_OUT"
  printf '  2) develop (Staging Pre-Release)\n' >&"$PROMPT_FD_OUT"
  local b_choice=""
  b_choice="$(ask_tty "Branch [1-2]" "1")"
  if [ "$b_choice" = "2" ]; then
    branch="develop"
  else
    branch="main"
  fi

  printf '\nChoose Private Repository authentication method:\n' >&"$PROMPT_FD_OUT"
  printf '  1) SSH Deploy Key (Recommended — auto-generates key if needed)\n' >&"$PROMPT_FD_OUT"
  printf '  2) HTTPS + Fine-Grained Personal Access Token (PAT)\n' >&"$PROMPT_FD_OUT"
  local auth_choice=""
  auth_choice="$(ask_tty "Auth method [1-2]" "1")"

  local owner_user="" owner_group="" owner_home=""
  owner_user="$(get_invoking_user)"
  owner_group="$(id -gn "$owner_user" 2>/dev/null || echo "$owner_user")"
  owner_home="$(get_user_home "$owner_user")"

  if [ -d "$target_dir" ] && [ -n "$(ls -A "$target_dir" 2>/dev/null || true)" ]; then
    warn "Directory ${target_dir} already exists and is not empty (and is not a valid portfolio repo)."
    local clear_dir="no"
    if [ "$NON_INTERACTIVE" = "true" ]; then
      if [ "${FORCE_CLEAR_DIR:-0}" != "1" ]; then
        err "Non-interactive mode refuses to delete the non-empty directory ${target_dir} (set FORCE_CLEAR_DIR=1 to override)."
        return 1
      fi
      clear_dir="yes"
    else
      clear_dir="$(prompt_yes_no "Clear ${target_dir} before cloning?" "no")"
    fi
    if [ "$clear_dir" != "yes" ]; then
      err "Clone canceled. Choose an empty directory or remove ${target_dir} first."
      return 1
    fi
    run_as_root rm -rf "$target_dir"
  fi

  run_as_root mkdir -p "$target_dir"
  run_as_root chown "${owner_user}:${owner_group}" "$target_dir" 2>/dev/null || true

  if [ "$auth_choice" = "2" ]; then
    local gh_user="" gh_pat=""
    gh_user="$(ask_tty "GitHub Username" "$REPO_OWNER" | tr -d '[:space:]')"
    gh_pat="$(ask_secret_tty "GitHub Fine-Grained PAT (Contents: Read-only)" | tr -d '[:space:]')"
    [ -n "$gh_user" ] || gh_user="$REPO_OWNER"
    [ -n "$gh_pat" ] || { err "Token cannot be empty."; return 1; }

    local askpass_file=""
    askpass_file="$(mktemp /tmp/portfolio-askpass.XXXXXX)"
    TEMP_CLEANUP_FILES+=("$askpass_file")
    cat > "$askpass_file" <<'EOF'
#!/bin/sh
case "$1" in
  *Username*) printf '%s\n' "${PORTFOLIO_GH_USER:-}" ;;
  *Password*) printf '%s\n' "${PORTFOLIO_GH_PAT:-}" ;;
esac
EOF
    chmod 755 "$askpass_file"

    log "Cloning private repository (${branch}) via HTTPS..."
    if ! run_as_user "$owner_user" env GIT_TERMINAL_PROMPT=0 GIT_ASKPASS="$askpass_file" \
      PORTFOLIO_GH_USER="$gh_user" PORTFOLIO_GH_PAT="$gh_pat" \
      git clone --branch "$branch" "$REPO_HTTPS_URL" "$target_dir"; then
      rm -f "$askpass_file"
      err "Clone failed. Verify your PAT has 'Contents: Read-only' permission on ${REPO_OWNER}/${REPO_NAME}."
      return 1
    fi
    rm -f "$askpass_file"

    local save_creds=""
    save_creds="$(prompt_yes_no "Save read-only PAT in ${owner_home}/.git-credentials (chmod 600) so future updates work in 1 click?" "yes")"
    if [ "$save_creds" = "yes" ]; then
      run_as_user "$owner_user" git -C "$target_dir" config credential.helper store
      local cred_file="${owner_home}/.git-credentials"
      local encoded_line="https://${gh_user}:${gh_pat}@github.com"
      local tmp_cred=""
      tmp_cred="$(mktemp)"
      if [ -f "$cred_file" ]; then
        grep -v '@github\.com$' "$cred_file" > "$tmp_cred" 2>/dev/null || true
      fi
      printf '%s\n' "$encoded_line" >> "$tmp_cred"
      run_as_user "$owner_user" cp "$tmp_cred" "$cred_file"
      run_as_user "$owner_user" chmod 600 "$cred_file"
      rm -f "$tmp_cred"
      ok "Saved read-only credential for ${owner_user} (${cred_file})."
    fi
    unset gh_pat
  else
    local ssh_dir="${owner_home}/.ssh"
    local key_path="${ssh_dir}/github_portfolio"
    local cfg_path="${ssh_dir}/config"

    run_as_user "$owner_user" mkdir -p "$ssh_dir"
    run_as_user "$owner_user" chmod 700 "$ssh_dir"

    if [ ! -f "$key_path" ]; then
      log "Generating dedicated ed25519 SSH Deploy Key at ${key_path}..."
      run_as_user "$owner_user" ssh-keygen -t ed25519 -C "portfolio-deploy@$(hostname -s 2>/dev/null || echo ubuntu)" -f "$key_path" -N "" >/dev/null
    fi

    if [ ! -f "$cfg_path" ] || ! grep -q "$key_path" "$cfg_path" 2>/dev/null; then
      local ssh_block=""
      ssh_block=$(cat <<EOF
Host github.com
  HostName github.com
  User git
  IdentityFile ${key_path}
  IdentitiesOnly yes
  StrictHostKeyChecking accept-new
EOF
)
      if [ -f "$cfg_path" ] && grep -qiE '^[[:space:]]*Host[[:space:]]+github\.com' "$cfg_path" 2>/dev/null; then
        local tmp_ssh_cfg=""
        tmp_ssh_cfg="$(mktemp)"
        {
          printf '%s\n\n' "$ssh_block"
          cat "$cfg_path"
        } > "$tmp_ssh_cfg"
        run_as_user "$owner_user" cp "$tmp_ssh_cfg" "$cfg_path"
        rm -f "$tmp_ssh_cfg"
      else
        printf '\n%s\n' "$ssh_block" | run_as_user "$owner_user" tee -a "$cfg_path" >/dev/null
      fi
      run_as_user "$owner_user" chmod 600 "$cfg_path"
    fi

    printf '\n%s┌─────────────────────────────────────────────────────────────────────────┐%s\n' "$C_CHERRY" "$C_RESET" >&"$PROMPT_FD_OUT"
    printf '%s│  Add this SSH Public Key to GitHub Deploy Keys (Read-Only):             │%s\n' "$C_CHERRY" "$C_RESET" >&"$PROMPT_FD_OUT"
    printf '%s│  GitHub -> %s/%s -> Settings -> Deploy keys -> Add%s\n' "$C_CHERRY" "$REPO_OWNER" "$REPO_NAME" "$C_RESET" >&"$PROMPT_FD_OUT"
    printf '%s└─────────────────────────────────────────────────────────────────────────┘%s\n\n' "$C_CHERRY" "$C_RESET" >&"$PROMPT_FD_OUT"
    cat "${key_path}.pub" >&"$PROMPT_FD_OUT"
    printf '\n' >&"$PROMPT_FD_OUT"

    local ssh_cmd="ssh -i ${key_path} -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new"
    while true; do
      press_enter
      local ssh_out=""
      ssh_out="$(run_as_user "$owner_user" ssh -i "$key_path" -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new -o BatchMode=yes -o ConnectTimeout=10 -T git@github.com 2>&1 || true)"
      if printf '%s' "$ssh_out" | grep -qi "successfully authenticated"; then
        ok "GitHub SSH Deploy Key authenticated!"
        break
      fi
      warn "SSH authentication check output: ${ssh_out}"
      if [ "$(prompt_yes_no "Retry SSH authentication check?" "yes")" != "yes" ]; then
        return 1
      fi
    done

    log "Cloning private repository (${branch}) via SSH..."
    run_as_user "$owner_user" env GIT_SSH_COMMAND="$ssh_cmd" git clone --branch "$branch" "$REPO_SSH_URL" "$target_dir" || return 1
    run_as_user "$owner_user" git -C "$target_dir" config core.sshCommand "$ssh_cmd" || true
  fi

  APP_DIR="$target_dir"
  ENV_FILE="${APP_DIR}/.env"
  save_deploy_config
  ok "Private repository cloned into ${APP_DIR}."
  return 0
}

# -----------------------------------------------------------------------------
# Nginx & SSL Helpers
# -----------------------------------------------------------------------------
write_nginx_http_config() {
  local conf_path="$1"
  local server_names="$2"
  local host_port="$3"
  local tmp_ng=""
  tmp_ng="$(mktemp)"
  cat > "$tmp_ng" <<EOF
server {
    listen 80;
    listen [::]:80;
    server_name ${server_names};

    server_tokens off;
    client_max_body_size 32m;

    add_header X-Content-Type-Options "nosniff" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;

    location / {
        proxy_pass http://127.0.0.1:${host_port};
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "";
        proxy_set_header Host \$http_host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_set_header X-Forwarded-Host \$http_host;
        proxy_set_header X-Forwarded-Port \$server_port;
        proxy_buffering off;
        proxy_read_timeout 120s;
        proxy_send_timeout 120s;
    }
}
EOF
  run_as_root install -m 644 "$tmp_ng" "$conf_path"
  rm -f "$tmp_ng"
}

write_nginx_custom_ssl_config() {
  local conf_path="$1"
  local server_names="$2"
  local host_port="$3"
  local fullchain="$4"
  local privkey="$5"
  local tmp_ng=""
  tmp_ng="$(mktemp)"
  cat > "$tmp_ng" <<EOF
server {
    listen 80;
    listen [::]:80;
    server_name ${server_names};
    return 301 https://\$host\$request_uri;
}

server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name ${server_names};

    ssl_certificate ${fullchain};
    ssl_certificate_key ${privkey};
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_prefer_server_ciphers on;

    server_tokens off;
    client_max_body_size 32m;

    add_header X-Content-Type-Options "nosniff" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;

    location / {
        proxy_pass http://127.0.0.1:${host_port};
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "";
        proxy_set_header Host \$http_host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto https;
        proxy_set_header X-Forwarded-Host \$http_host;
        proxy_set_header X-Forwarded-Port 443;
        proxy_buffering off;
        proxy_read_timeout 120s;
        proxy_send_timeout 120s;
    }
}
EOF
  run_as_root install -m 644 "$tmp_ng" "$conf_path"
  rm -f "$tmp_ng"
}

ensure_port_80_ready_for_nginx() {
  if run_as_root systemctl is-active --quiet apache2 2>/dev/null; then
    warn "Apache2 is active and occupying port 80/443."
    if [ "$NON_INTERACTIVE" = "true" ] || [ "$(prompt_yes_no "Stop and disable Apache2 so Nginx can bind ports 80/443?" "yes")" = "yes" ]; then
      run_as_root systemctl disable --now apache2 >/dev/null 2>&1 || true
      ok "Stopped and disabled Apache2."
    else
      warn "Leaving Apache2 running — Nginx reload may fail if port 80 is in use."
    fi
  fi
}

extract_nginx_server_names() {
  local conf_path="$1"
  [ -f "$conf_path" ] || return 0
  awk '
    /server_name[[:space:]]+/ {
      sub(/.*server_name[[:space:]]+/, "");
      sub(/;.*/, "");
      for (i = 1; i <= NF; i++) {
        if ($i != "_" && $i != "") print $i;
      }
    }
  ' "$conf_path" | awk '!seen[$0]++'
}

configure_ufw_safe() {
  if command -v ufw >/dev/null 2>&1 && run_as_root ufw status 2>/dev/null | grep -q "Status: active"; then
    log "Ensuring UFW firewall allows OpenSSH, 80/tcp, and 443/tcp..."
    local ssh_port="22" detected_port=""
    if command -v sshd >/dev/null 2>&1; then
      detected_port="$(run_as_root sshd -T 2>/dev/null | awk 'tolower($1)=="port" {print $2; exit}')"
      case "$detected_port" in
        ''|*[!0-9]*) ;; # missing or invalid output — keep default 22
        *) ssh_port="$detected_port" ;;
      esac
    fi
    if [ "$ssh_port" != "22" ]; then
      warn "sshd is configured on port ${ssh_port}; allowing that port in UFW instead of 22."
    fi
    run_as_root ufw allow "${ssh_port}/tcp" >/dev/null 2>&1 || true
    run_as_root ufw allow 80/tcp >/dev/null 2>&1 || true
    run_as_root ufw allow 443/tcp >/dev/null 2>&1 || true
  fi
}

# -----------------------------------------------------------------------------
# Compose & Readiness Helpers
# -----------------------------------------------------------------------------
run_docker() {
  if [ "$(id -u)" -eq 0 ] || docker info >/dev/null 2>&1; then
    docker "$@"
  else
    run_as_root docker "$@"
  fi
}

compose_cmd() {
  run_docker compose --project-directory "$APP_DIR" -f "$APP_DIR/docker-compose.yml" --env-file "$ENV_FILE" "$@"
}

wait_for_local_readyz() {
  local host_port="$1"
  local ready_url="http://127.0.0.1:${host_port}/api/readyz"
  local health_url="http://127.0.0.1:${host_port}/api/healthz"
  log "Waiting for application readiness on 127.0.0.1:${host_port} ..."
  local _i=0
  for _i in $(seq 1 40); do
    if curl -fsS "$ready_url" 2>/dev/null | grep -q '"status":"ready"'; then
      HEALTH_JSON="$(curl -fsS "$health_url" 2>/dev/null || echo '{}')"
      ok "Application is healthy and ready on 127.0.0.1:${host_port}."
      return 0
    fi
    sleep 3
  done
  warn "Readiness check timed out after 120s."
  local diag_tmp=""
  diag_tmp="$(mktemp)"
  {
    echo "=== Container Status ==="
    compose_cmd ps 2>&1 || true
    echo "=== Probe Response (${ready_url}) ==="
    curl -sS "$ready_url" 2>&1 || echo "NO_HTTP_RESPONSE"
    echo ""
    echo "=== Recent App Logs (last 60 lines) ==="
    compose_cmd logs --tail=60 app 2>&1 || true
    echo "=== Recent Redis Logs (last 20 lines) ==="
    compose_cmd logs --tail=20 redis 2>&1 || true
  } > "$diag_tmp"
  cat "$diag_tmp"
  append_file_to_log "$diag_tmp"
  rm -f "$diag_tmp"
  err "Application container started, but /api/readyz is not ready."
  return 1
}

build_and_start_stack() {
  local extra_flags="${1:-}"
  log "Validating docker-compose.yml configuration..."
  compose_cmd config --quiet

  log "Pulling Redis base image..."
  compose_cmd pull redis >/dev/null 2>&1 || true

  log "Building & starting Docker containers (live output -> ${LOG_FILE})..."
  local rc=0
  if [ "$extra_flags" = "--no-cache" ]; then
    compose_cmd build --no-cache 2>&1 | run_as_root tee -a "$LOG_FILE" || rc=$?
    if [ "$rc" -eq 0 ]; then
      compose_cmd up -d --remove-orphans 2>&1 | run_as_root tee -a "$LOG_FILE" || rc=$?
    fi
  else
    compose_cmd up -d --build --remove-orphans 2>&1 | run_as_root tee -a "$LOG_FILE" || rc=$?
  fi
  return "$rc"
}

print_summary_box() {
  local title="$1"
  local domain_val="$2"
  local ssl_status="$3"
  local host_port="$4"
  local branch_val="$5"
  local app_ver="$6"
  printf '\n%s┌─────────────────────────────────────────────────────────────────────────┐%s\n' "$C_CHERRY" "$C_RESET"
  printf '%s│  %s%s\n' "$C_CHERRY" "$title" "$C_RESET"
  printf '%s├─────────────────────────────────────────────────────────────────────────┤%s\n' "$C_CHERRY" "$C_RESET"
  printf '  %-15s : https://%s\n' "Public URL" "$domain_val"
  printf '  %-15s : https://%s/admin/login\n' "Admin Panel" "$domain_val"
  printf '  %-15s : %s\n' "SSL Status" "$ssl_status"
  printf '  %-15s : 127.0.0.1:%s (private loopback; zero public :3000)\n' "App Binding" "$host_port"
  printf '  %-15s : %s (%s)\n' "Version/Branch" "$app_ver" "$branch_val"
  printf '  %-15s : %s\n' "Install Dir" "$APP_DIR"
  printf '  %-15s : portfolio-deploy\n' "Manage Console"
  printf '%s└─────────────────────────────────────────────────────────────────────────┘%s\n\n' "$C_CHERRY" "$C_RESET"
}

# -----------------------------------------------------------------------------
# Core Action 1: Install Portfolio Stack
# -----------------------------------------------------------------------------
install_portfolio() {
  install_host_prerequisites || return 1

  if [ -z "$APP_DIR" ] || ! is_valid_app_dir "$APP_DIR"; then
    if [ "$NON_INTERACTIVE" = "true" ]; then
      err "Run inside a cloned repository when using --non-interactive."
      return 1
    fi
    clone_private_repo_wizard || return 1
  fi

  save_deploy_config
  ensure_swap_if_low_ram

  if [ ! -f "$ENV_FILE" ]; then
    cp "$APP_DIR/.env.example" "$ENV_FILE"
    chmod 600 "$ENV_FILE"
    log "Created ${ENV_FILE} from .env.example."
  fi
  remove_env_var "COMPOSE_FILE" "$ENV_FILE"

  local pub_ip existing_domain existing_url existing_port existing_user existing_email existing_secret existing_redis existing_pass
  pub_ip="$(detect_public_ip)"
  existing_domain="$(read_env_var DOMAIN "$ENV_FILE")"
  existing_url="$(read_env_var APP_URL "$ENV_FILE")"
  if [ -z "$existing_domain" ] && [ -n "$existing_url" ] && [ "$existing_url" != "http://localhost:3000" ]; then
    existing_domain="$(normalize_domain "$existing_url")"
  fi

  existing_port="$(read_env_var HOST_PORT "$ENV_FILE")"
  existing_email="$(read_env_var SSL_EMAIL "$ENV_FILE")"
  existing_secret="$(read_env_var SESSION_SECRET "$ENV_FILE")"
  existing_redis="$(read_env_var REDIS_PASSWORD "$ENV_FILE")"

  local domain_val="" include_www="no" ssl_mode="letsencrypt"
  local custom_fullchain="" custom_privkey=""
  local ssl_email="" admin_user="admin" admin_pass=""

  if [ "$NON_INTERACTIVE" = "false" ]; then
    printf '\n%sDomain, SSL & Admin Configuration%s\n' "$C_CHERRY" "$C_RESET" >&"$PROMPT_FD_OUT"
    printf 'Server Public IP: %s%s%s\n\n' "$C_BOLD" "$pub_ip" "$C_RESET" >&"$PROMPT_FD_OUT"

    while true; do
      local raw_dom=""
      raw_dom="$(ask_tty "1) Domain Name (e.g. portfolio.example.com)" "$existing_domain")"
      domain_val="$(normalize_domain "$raw_dom")"
      if validate_domain "$domain_val"; then
        break
      fi
      printf '%sPlease enter a valid domain name (IP addresses and localhost cannot receive Let'\''s Encrypt SSL).%s\n' "$C_YELLOW" "$C_RESET" >&"$PROMPT_FD_OUT"
    done

    local dns_state=""
    dns_state="$(check_domain_dns_matches_ip "$domain_val" "$pub_ip")"
    case "$dns_state" in
      matched)
        ok "DNS A record for ${domain_val} already points to ${pub_ip}."
        ;;
      unresolved)
        warn "DNS A record for ${domain_val} did not resolve yet. You can continue, and issue/renew SSL once DNS points to ${pub_ip}."
        ;;
      mismatch:*)
        warn "DNS A record for ${domain_val} currently resolves to ${dns_state#mismatch:} (server IP is ${pub_ip})."
        ;;
    esac

    case "$domain_val" in
      www.*) ;;
      *)
        include_www="$(prompt_yes_no "2) Also include www.${domain_val} in Nginx & SSL?" "no")"
        ;;
    esac

    printf '\n3) Choose SSL Mode:\n' >&"$PROMPT_FD_OUT"
    printf '   1) Let'\''s Encrypt Automatic HTTPS (Recommended)\n' >&"$PROMPT_FD_OUT"
    printf '   2) Custom TLS Certificate Files (fullchain.pem + privkey.pem)\n' >&"$PROMPT_FD_OUT"
    printf '   3) HTTP Only (e.g., behind Cloudflare Flexible Proxy)\n' >&"$PROMPT_FD_OUT"
    local ssl_choice=""
    ssl_choice="$(ask_tty "Select SSL option [1-3]" "1")"
    case "$ssl_choice" in
      2)
        ssl_mode="custom"
        while true; do
          custom_fullchain="$(ask_tty "   Path to SSL fullchain.pem" "")"
          [ -f "$custom_fullchain" ] && break
          printf '%sFile not found: %s%s\n' "$C_YELLOW" "$custom_fullchain" "$C_RESET" >&"$PROMPT_FD_OUT"
        done
        while true; do
          custom_privkey="$(ask_tty "   Path to SSL privkey.pem" "")"
          [ -f "$custom_privkey" ] && break
          printf '%sFile not found: %s%s%s\n' "$C_YELLOW" "$custom_privkey" "$C_RESET" >&"$PROMPT_FD_OUT"
        done
        ;;
      3)
        ssl_mode="http"
        ;;
      *)
        ssl_mode="letsencrypt"
        ;;
    esac

    if [ "$ssl_mode" = "letsencrypt" ]; then
      while true; do
        ssl_email="$(ask_tty "4) Email for Let's Encrypt SSL renewal notices" "${existing_email:-admin@${domain_val}}")"
        [ -n "$ssl_email" ] && break
      done
    else
      ssl_email="${existing_email:-admin@${domain_val}}"
    fi

    printf '\n5) Initial Admin Account Setup (optional — or press Enter to create via /admin/login web UI):\n' >&"$PROMPT_FD_OUT"
    while true; do
      admin_user="$(ask_tty "   Admin Username" "admin")"
      if [ "${#admin_user}" -ge 3 ]; then
        break
      fi
      printf '%sUsername must be at least 3 characters.%s\n' "$C_YELLOW" "$C_RESET" >&"$PROMPT_FD_OUT"
    done
    while true; do
      admin_pass="$(ask_secret_tty "   Initial Admin Password (min 12 chars, or Enter to set in web UI)")"
      if [ -z "$admin_pass" ] || [ "${#admin_pass}" -ge 12 ]; then
        break
      fi
      printf '%sPassword must be at least 12 characters (or leave empty).%s\n' "$C_YELLOW" "$C_RESET" >&"$PROMPT_FD_OUT"
    done
  else
    domain_val="$(normalize_domain "$existing_domain")"
    validate_domain "$domain_val" || { err "Valid DOMAIN must be configured in ${ENV_FILE} for --non-interactive."; return 1; }
    ssl_email="${existing_email:-admin@${domain_val}}"
  fi

  local host_port_val=""
  if [ -n "$existing_port" ]; then
    host_port_val="$existing_port"
  else
    host_port_val="$(pick_loopback_port 3000)"
  fi

  local app_url_val="https://${domain_val}"
  [ "$ssl_mode" = "http" ] && app_url_val="http://${domain_val}"

  local session_val="$existing_secret"
  if [ -z "$session_val" ] || [ "${#session_val}" -lt 32 ]; then
    session_val="$(openssl rand -hex 32)"
    log "Generated 64-char SESSION_SECRET."
  fi

  local redis_val="$existing_redis"
  if [ -z "$redis_val" ] || [ "${#redis_val}" -lt 16 ]; then
    redis_val="$(openssl rand -hex 24)"
    log "Generated 48-char REDIS_PASSWORD."
  fi

  upsert_env_var "NODE_ENV" "production" "$ENV_FILE"
  upsert_env_var "PORT" "3000" "$ENV_FILE"
  upsert_env_var "HOST_PORT" "$host_port_val" "$ENV_FILE"
  upsert_env_var "DOMAIN" "$domain_val" "$ENV_FILE"
  upsert_env_var "SSL_EMAIL" "$ssl_email" "$ENV_FILE"
  upsert_env_var "APP_URL" "$app_url_val" "$ENV_FILE"
  upsert_env_var "DATABASE_URL" "file:/data/database/portfolio.sqlite" "$ENV_FILE"
  upsert_env_var "STORAGE_ROOT" "/data/storage" "$ENV_FILE"
  upsert_env_var "AUTO_SEED" "true" "$ENV_FILE"
  upsert_env_var "SESSION_SECRET" "$session_val" "$ENV_FILE"
  upsert_env_var "REDIS_PASSWORD" "$redis_val" "$ENV_FILE"

  build_and_start_stack || return 1
  wait_for_local_readyz "$host_port_val" || return 1

  if [ -n "$admin_pass" ]; then
    log "Bootstrapping initial administrator account (${admin_user})..."
    compose_cmd exec -T -u 1001:1001 \
      -e ADMIN_BOOTSTRAP_USERNAME="$admin_user" \
      -e ADMIN_BOOTSTRAP_EMAIL="$ssl_email" \
      -e ADMIN_BOOTSTRAP_PASSWORD="$admin_pass" \
      app ./node_modules/.bin/tsx scripts/seed.ts || warn "Admin bootstrap skipped; claim via /admin/login."
    unset admin_pass
  fi

  configure_ufw_safe
  ensure_port_80_ready_for_nginx

  local server_names="$domain_val"
  local certbot_domains=(-d "$domain_val")
  if [ "$include_www" = "yes" ]; then
    server_names="${domain_val} www.${domain_val}"
    certbot_domains+=(-d "www.${domain_val}")
  fi

  local nginx_avail="/etc/nginx/sites-available/${domain_val}.conf"
  local nginx_enabled="/etc/nginx/sites-enabled/${domain_val}.conf"
  local ssl_status="HTTP only"

  if [ "$ssl_mode" = "custom" ]; then
    log "Writing Nginx HTTPS config with custom TLS certificate..."
    write_nginx_custom_ssl_config "$nginx_avail" "$server_names" "$host_port_val" "$custom_fullchain" "$custom_privkey"
    run_as_root ln -sf "$nginx_avail" "$nginx_enabled"
    run_as_root rm -f /etc/nginx/sites-enabled/default
    run_as_root nginx -t
    run_as_root systemctl enable --now nginx
    run_as_root systemctl reload nginx
    ssl_status="active (custom TLS certificate)"
  elif [ "$ssl_mode" = "http" ]; then
    log "Writing Nginx HTTP reverse-proxy config..."
    write_nginx_http_config "$nginx_avail" "$server_names" "$host_port_val"
    run_as_root ln -sf "$nginx_avail" "$nginx_enabled"
    run_as_root rm -f /etc/nginx/sites-enabled/default
    run_as_root nginx -t
    run_as_root systemctl enable --now nginx
    run_as_root systemctl reload nginx
    ssl_status="HTTP only (http://${domain_val})"
  else
    local le_fullchain="/etc/letsencrypt/live/${domain_val}/fullchain.pem"
    local le_privkey="/etc/letsencrypt/live/${domain_val}/privkey.pem"
    local le_covers_www="yes"
    if [ "$include_www" = "yes" ] && [ -f "$le_fullchain" ]; then
      if ! run_as_root openssl x509 -in "$le_fullchain" -noout -text 2>/dev/null | grep -q "DNS:www\.${domain_val}"; then
        le_covers_www="no"
      fi
    fi

    if [ -f "$le_fullchain" ] && [ -f "$le_privkey" ] && [ "$le_covers_www" = "yes" ]; then
      log "Existing Let's Encrypt certificate found for ${domain_val}; syncing Nginx config & reloading..."
      write_nginx_custom_ssl_config "$nginx_avail" "$server_names" "$host_port_val" "$le_fullchain" "$le_privkey"
      run_as_root ln -sf "$nginx_avail" "$nginx_enabled"
      run_as_root rm -f /etc/nginx/sites-enabled/default
      run_as_root nginx -t
      run_as_root systemctl enable --now nginx
      run_as_root systemctl reload nginx
      ssl_status="active (Let's Encrypt HTTPS)"
    else
      log "Configuring Nginx reverse proxy for ${server_names} -> 127.0.0.1:${host_port_val}..."
      write_nginx_http_config "$nginx_avail" "$server_names" "$host_port_val"
      run_as_root ln -sf "$nginx_avail" "$nginx_enabled"
      run_as_root rm -f /etc/nginx/sites-enabled/default
      run_as_root nginx -t
      run_as_root systemctl enable --now nginx
      run_as_root systemctl reload nginx

      log "Requesting Let's Encrypt SSL certificate via Certbot..."
      local expand_flag=()
      [ "${#certbot_domains[@]}" -gt 2 ] && expand_flag=(--expand)
      if run_as_root certbot --nginx "${certbot_domains[@]}" "${expand_flag[@]}" \
        --non-interactive \
        --agree-tos \
        --email "$ssl_email" \
        --redirect; then
        run_as_root systemctl enable --now certbot.timer >/dev/null 2>&1 || true
        ssl_status="active (Let's Encrypt HTTPS)"
        curl -fsS --max-time 10 "https://${domain_val}/api/readyz" >/dev/null 2>&1 || warn "HTTPS probe returned non-200; verify DNS propagation."
      else
        ssl_status="pending DNS (HTTP ready; re-run SSL setup in Network Menu once DNS points to ${pub_ip})"
        warn "Certbot could not issue SSL yet — ensure DNS A record for ${domain_val} points to ${pub_ip}."
      fi
    fi
  fi

  install_global_command_from_file "$APP_DIR/scripts/ubuntu.sh" || warn "Failed to install global portfolio-deploy command."
  local current_branch="" app_ver=""
  current_branch="$(run_git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "main")"
  app_ver="$(read_pkg_version "$APP_DIR" 2>/dev/null || echo "$SCRIPT_VERSION")"
  print_summary_box "Deployment Complete — Portfolio & CMS is LIVE" "$domain_val" "$ssl_status" "$host_port_val" "$current_branch" "$app_ver"
  [ "$NON_INTERACTIVE" = "false" ] && press_enter
  return 0
}

# -----------------------------------------------------------------------------
# Backup & Restore Helpers (Host-persisted SHA-256 verified archives)
# -----------------------------------------------------------------------------
create_host_backup() {
  is_valid_app_dir "$APP_DIR" || { err "Portfolio is not installed."; return 1; }
  if ! compose_cmd ps --status running --services 2>/dev/null | grep -qx 'app'; then
    err "App container must be running to take an online WAL snapshot."
    return 1
  fi
  mkdir -p "$APP_DIR/backups"
  log "Creating WAL-safe SQLite + persistent media backup inside container..."
  compose_cmd exec -T app ./scripts/backup.sh || return 1

  local container_id="" latest_name=""
  container_id="$(compose_cmd ps -q app | head -n 1)"
  latest_name="$(compose_cmd exec -T app sh -c 'ls -1t ./backups/portfolio-backup-*.tar.gz 2>/dev/null | head -n 1 | xargs -r basename' | tr -d '\r\n')"
  if [ -z "$container_id" ] || [ -z "$latest_name" ]; then
    err "Backup archive could not be located inside container."
    return 1
  fi

  run_docker cp "${container_id}:/app/backups/${latest_name}" "$APP_DIR/backups/${latest_name}"
  run_docker cp "${container_id}:/app/backups/${latest_name}.sha256" "$APP_DIR/backups/${latest_name}.sha256" 2>/dev/null || true
  compose_cmd exec -T app sh -c "rm -f /app/backups/${latest_name} /app/backups/${latest_name}.sha256" >/dev/null 2>&1 || true

  # Rewrite sha256 relative path cleanly for host restore-test.sh
  if command -v sha256sum >/dev/null 2>&1; then
    (cd "$APP_DIR/backups" && sha256sum "$latest_name" > "${latest_name}.sha256")
  fi

  ok "Host backup saved: ${APP_DIR}/backups/${latest_name}"
  if [ -x "$APP_DIR/scripts/restore-test.sh" ]; then
    (cd "$APP_DIR" && ./scripts/restore-test.sh "./backups/${latest_name}")
  fi
  return 0
}

# -----------------------------------------------------------------------------
# Core Action 2: Update from Private GitHub
# -----------------------------------------------------------------------------
update_portfolio() {
  is_valid_app_dir "$APP_DIR" || { err "No repository found. Run Install first."; return 1; }
  [ -f "$ENV_FILE" ] || { err "${ENV_FILE} not found. Run Install first."; return 1; }
  command -v docker >/dev/null 2>&1 || { err "Docker is required."; return 1; }
  remove_env_var "COMPOSE_FILE" "$ENV_FILE"

  local branch="$TARGET_BRANCH"
  if [ -z "$branch" ]; then
    branch="$(run_git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "main")"
    [ "$branch" = "HEAD" ] || [ -z "$branch" ] && branch="main"
  fi

  log "Checking origin/${branch} for updates..."
  run_git fetch origin "$branch" || {
    err "Failed to fetch origin/${branch}. Check SSH Deploy Key or Git PAT credentials."
    return 1
  }

  local local_sha="" remote_sha=""
  local_sha="$(run_git rev-parse HEAD 2>/dev/null || echo "local")"
  remote_sha="$(run_git rev-parse FETCH_HEAD 2>/dev/null || run_git rev-parse "origin/${branch}" 2>/dev/null || echo "remote")"

  if [ "$local_sha" = "$remote_sha" ] && [ "$NON_INTERACTIVE" = "false" ] && [ "$MODE" = "menu" ]; then
    ok "Already up to date on '${branch}' (${local_sha:0:7})."
    local action_choice=""
    printf '\nOptions:\n' >&"$PROMPT_FD_OUT"
    printf '  1) Force rebuild containers anyway\n' >&"$PROMPT_FD_OUT"
    printf '  2) Switch branch (main <-> develop)\n' >&"$PROMPT_FD_OUT"
    printf '  0) Return to menu\n' >&"$PROMPT_FD_OUT"
    action_choice="$(ask_tty "Choose [0-2]" "0")"
    case "$action_choice" in
      1) ;;
      2)
        if [ "$branch" = "main" ]; then branch="develop"; else branch="main"; fi
        run_git fetch origin "$branch" || return 1
        ;;
      *) return 0 ;;
    esac
  fi

  if compose_cmd ps --status running --services 2>/dev/null | grep -qx 'app'; then
    create_host_backup || warn "Pre-update backup failed; continuing update carefully."
  fi

  log "Pulling latest commits from origin/${branch}..."
  if run_git show-ref --verify --quiet "refs/heads/${branch}"; then
    run_git checkout "$branch"
    run_git merge --ff-only FETCH_HEAD
  else
    run_git checkout -b "$branch" FETCH_HEAD
  fi

  install_global_command_from_file "$APP_DIR/scripts/ubuntu.sh" || true

  build_and_start_stack || return 1
  run_docker image prune -f >/dev/null 2>&1 || true

  local host_port_val="" domain_val="" app_ver="" commit_sha=""
  host_port_val="$(read_env_var HOST_PORT "$ENV_FILE")"
  host_port_val="${host_port_val:-3000}"
  domain_val="$(read_env_var DOMAIN "$ENV_FILE")"

  wait_for_local_readyz "$host_port_val" || return 1

  if command -v nginx >/dev/null 2>&1; then
    run_as_root nginx -t >/dev/null 2>&1 && run_as_root systemctl reload nginx || true
  fi

  commit_sha="$(run_git rev-parse --short HEAD 2>/dev/null || echo "unknown")"
  app_ver="$(read_pkg_version "$APP_DIR" 2>/dev/null || echo "$SCRIPT_VERSION")"
  SCRIPT_VERSION="$app_ver"

  print_summary_box "Update Complete — Running Latest Build (${commit_sha})" "${domain_val:-localhost}" "Preserved" "$host_port_val" "$branch" "$app_ver"
  [ "$NON_INTERACTIVE" = "false" ] && [ "$MODE" = "menu" ] && press_enter
  return 0
}

# -----------------------------------------------------------------------------
# Core Action 3: Restart Services
# -----------------------------------------------------------------------------
restart_services() {
  is_valid_app_dir "$APP_DIR" || { err "Portfolio is not installed."; return 1; }
  [ -f "$ENV_FILE" ] || { err "${ENV_FILE} not found."; return 1; }
  log "Restarting Docker Compose services..."
  compose_cmd restart
  local host_port_val=""
  host_port_val="$(read_env_var HOST_PORT "$ENV_FILE")"
  wait_for_local_readyz "${host_port_val:-3000}" || return 1
  if command -v nginx >/dev/null 2>&1; then
    run_as_root nginx -t >/dev/null 2>&1 && run_as_root systemctl reload nginx || true
  fi
  ok "Containers and Nginx restarted cleanly."
  press_enter
}

# -----------------------------------------------------------------------------
# Core Action 4: Edit Settings (.env)
# -----------------------------------------------------------------------------
edit_settings_menu() {
  is_valid_app_dir "$APP_DIR" && [ -f "$ENV_FILE" ] || { err "No .env found. Run Install first."; press_enter; return 0; }

  local before_hash="" after_hash="" before_domain="" before_port="" before_url=""
  before_hash="$(sha256sum "$ENV_FILE" | awk '{print $1}')"
  before_domain="$(read_env_var DOMAIN "$ENV_FILE")"
  before_port="$(read_env_var HOST_PORT "$ENV_FILE")"
  before_url="$(read_env_var APP_URL "$ENV_FILE")"

  printf '\nSettings Editor (.env)\n' >&"$PROMPT_FD_OUT"
  printf '  1) Guided quick settings (Domain, Cache TTL, Upload Size, CDN URL, Auto-Seed)\n' >&"$PROMPT_FD_OUT"
  printf '  2) Open full %s in nano / vi\n' "$ENV_FILE" >&"$PROMPT_FD_OUT"
  printf '  0) Back\n' >&"$PROMPT_FD_OUT"
  local choice=""
  choice="$(ask_tty "Choose [0-2]" "1")"
  case "$choice" in
    1)
      local cur_dom="" cur_ttl="" cur_max="" cur_cdn="" cur_seed=""
      cur_dom="$(read_env_var DOMAIN "$ENV_FILE")"
      cur_ttl="$(read_env_var CACHE_TTL "$ENV_FILE")"
      cur_max="$(read_env_var UPLOAD_MAX_SIZE "$ENV_FILE")"
      cur_cdn="$(read_env_var MEDIA_PUBLIC_URL "$ENV_FILE")"
      cur_seed="$(read_env_var AUTO_SEED "$ENV_FILE")"

      local new_dom="" scheme="https"
      [[ "$before_url" == http://* ]] && scheme="http"
      new_dom="$(normalize_domain "$(ask_tty "Domain" "$cur_dom")")"
      if [ -n "$new_dom" ] && validate_domain "$new_dom"; then
        upsert_env_var "DOMAIN" "$new_dom" "$ENV_FILE"
        upsert_env_var "APP_URL" "${scheme}://${new_dom}" "$ENV_FILE"
      fi
      upsert_env_var "CACHE_TTL" "$(ask_tty "Cache TTL (seconds)" "${cur_ttl:-300}")" "$ENV_FILE"
      upsert_env_var "UPLOAD_MAX_SIZE" "$(ask_tty "Max upload size (bytes)" "${cur_max:-26214400}")" "$ENV_FILE"
      local new_cdn=""
      new_cdn="$(ask_tty "CDN Public Media URL (blank for local /api/media)" "$cur_cdn")"
      upsert_env_var "MEDIA_PUBLIC_URL" "$new_cdn" "$ENV_FILE"
      upsert_env_var "AUTO_SEED" "$(ask_tty "AUTO_SEED (true/false)" "${cur_seed:-true}")" "$ENV_FILE"
      ;;
    2)
      local editor_cmd="vi"
      command -v nano >/dev/null 2>&1 && editor_cmd="nano"
      "$editor_cmd" "$ENV_FILE"
      chmod 600 "$ENV_FILE"
      ;;
    *)
      return 0
      ;;
  esac

  after_hash="$(sha256sum "$ENV_FILE" | awk '{print $1}')"
  if [ "$before_hash" = "$after_hash" ]; then
    log "No changes detected in .env."
    press_enter
    return 0
  fi

  log "Validating updated .env & recreating containers..."
  compose_cmd config --quiet || { err "Invalid .env configuration; please fix ${ENV_FILE}."; press_enter; return 1; }
  compose_cmd up -d --remove-orphans

  local after_domain="" after_port=""
  after_domain="$(read_env_var DOMAIN "$ENV_FILE")"
  after_port="$(read_env_var HOST_PORT "$ENV_FILE")"
  after_port="${after_port:-3000}"

  if [ "$after_domain" != "$before_domain" ] || [ "$after_port" != "$before_port" ]; then
    if [ -n "$before_domain" ] && [ "$after_domain" != "$before_domain" ]; then
      run_as_root rm -f "/etc/nginx/sites-enabled/${before_domain}.conf" "/etc/nginx/sites-available/${before_domain}.conf"
    fi
    if [ -n "$after_domain" ] && validate_domain "$after_domain"; then
      local target_ng="/etc/nginx/sites-available/${after_domain}.conf"
      if [ "$after_domain" = "$before_domain" ] && [ -f "$target_ng" ] && grep -q 'ssl_certificate' "$target_ng" 2>/dev/null; then
        log "Updating proxy_pass port to 127.0.0.1:${after_port} while preserving existing SSL config..."
        run_as_root sed -i "s|proxy_pass http://127\.0\.0\.1:[0-9]*;|proxy_pass http://127.0.0.1:${after_port};|g" "$target_ng"
        run_as_root nginx -t && run_as_root systemctl reload nginx
      else
        log "Updating Nginx server_name to ${after_domain} -> 127.0.0.1:${after_port}..."
        write_nginx_http_config "$target_ng" "$after_domain" "$after_port"
        run_as_root ln -sf "$target_ng" "/etc/nginx/sites-enabled/${after_domain}.conf"
        run_as_root nginx -t && run_as_root systemctl reload nginx
        warn "If domain changed, issue SSL in Network & SSL Menu."
      fi
    fi
  fi

  wait_for_local_readyz "$after_port" || return 1
  press_enter
}

# -----------------------------------------------------------------------------
# Core Action 5: Database & Backups Menu
# -----------------------------------------------------------------------------
db_inspect_summary() {
  if ! compose_cmd ps --status running --services 2>/dev/null | grep -qx 'app'; then
    warn "App container is not running."
    press_enter
    return 0
  fi
  clear
  show_banner
  printf '\n%sSQLite Database & Persistent Storage Summary%s\n\n' "$C_CHERRY" "$C_RESET"
  compose_cmd exec -T app sh -c '
    DB="${DATABASE_URL#file:}"
    DB="${DB%%\?*}"
    echo "Database Path : $DB"
    ls -lh "$DB"* 2>/dev/null || true
    echo ""
    node -e '\''
      import("./node_modules/@prisma/client/index.js").then(async ({ PrismaClient }) => {
        const p = new PrismaClient();
        const jm = await p.$queryRawUnsafe("PRAGMA journal_mode;");
        const ic = await p.$queryRawUnsafe("PRAGMA integrity_check;");
        console.log("PRAGMA journal_mode :", jm?.[0]?.journal_mode || "unknown");
        console.log("PRAGMA integrity    :", ic?.[0]?.integrity_check || "unknown");
        console.log("\nTable Record Counts:");
        const counts = {
          AdminUser: await p.adminUser.count(),
          Project: await p.project.count(),
          StackItem: await p.stackItem.count(),
          MediaAsset: await p.mediaAsset.count(),
          ContactSubmission: await p.contactSubmission.count(),
          AuditEvent: await p.auditEvent.count(),
          SiteSettings: await p.siteSettings.count()
        };
        for (const [k, v] of Object.entries(counts)) {
          console.log(`  ${k.padEnd(20)} ${v}`);
        }
        await p.$disconnect();
      }).catch((e) => { console.error(e); process.exit(1); });
    '\''
    echo ""
    echo "Persistent Storage (${STORAGE_ROOT:-/data/storage}):"
    du -sh "${STORAGE_ROOT:-/data/storage}"/* 2>/dev/null || true
  '
  press_enter
}

db_restore_archive() {
  local backup_dir="${APP_DIR}/backups"
  if [ ! -d "$backup_dir" ]; then
    warn "No backups directory found at ${backup_dir}."
    press_enter
    return 0
  fi
  local files=()
  local f=""
  while IFS= read -r f; do
    files+=("$f")
  done < <(ls -1t "${backup_dir}"/portfolio-backup-*.tar.gz 2>/dev/null || true)

  if [ "${#files[@]}" -eq 0 ]; then
    warn "No backup archives found in ${backup_dir}."
    press_enter
    return 0
  fi

  printf '\nAvailable Backups:\n' >&"$PROMPT_FD_OUT"
  local idx=1
  for f in "${files[@]}"; do
    printf '  %d) %s (%s)\n' "$idx" "$(basename "$f")" "$(du -h "$f" | awk '{print $1}')" >&"$PROMPT_FD_OUT"
    idx=$((idx + 1))
  done

  local pick=""
  pick="$(ask_tty "Select backup number to restore (0 to cancel)" "0")"
  if [ "$pick" = "0" ] || ! [[ "$pick" =~ ^[0-9]+$ ]] || [ "$pick" -gt "${#files[@]}" ]; then
    log "Restore canceled."
    press_enter
    return 0
  fi

  local chosen="${files[$((pick - 1))]}"
  if [ "$(prompt_yes_no "This will OVERWRITE the active SQLite database & media with $(basename "$chosen"). Continue?" "no")" != "yes" ]; then
    log "Restore canceled."
    press_enter
    return 0
  fi

  if [ -x "$APP_DIR/scripts/restore-test.sh" ]; then
    (cd "$APP_DIR" && ./scripts/restore-test.sh "$chosen") || return 1
  fi

  local work_dir=""
  work_dir="$(mktemp -d)"
  TEMP_CLEANUP_FILES+=("$work_dir")
  tar -xzf "$chosen" -C "$work_dir"

  log "Stopping app container cleanly before restoring volumes..."
  compose_cmd stop app

  log "Restoring SQLite database & persistent storage into Docker volumes..."
  compose_cmd run --rm --no-deps -T --entrypoint sh -v "${work_dir}:/restore_src:ro" app -c '
    set -eu
    rm -f /data/database/portfolio.sqlite*
    cp /restore_src/portfolio.sqlite /data/database/portfolio.sqlite
    mkdir -p /data/storage
    rm -rf /data/storage/*
    tar -xzf /restore_src/storage.tar.gz -C /data/storage
    chown -R 1001:1001 /data/database /data/storage
  '
  rm -rf "$work_dir"

  log "Starting app container and verifying readiness..."
  compose_cmd up -d app
  local host_port_val=""
  host_port_val="$(read_env_var HOST_PORT "$ENV_FILE")"
  wait_for_local_readyz "${host_port_val:-3000}" || return 1
  ok "Backup restored and verified live."
  press_enter
}

db_run_migrations_seed() {
  if ! compose_cmd ps --status running --services 2>/dev/null | grep -qx 'app'; then
    warn "App container must be running."
    press_enter
    return 0
  fi
  log "Running Prisma migrate deploy & idempotent seed check..."
  compose_cmd exec -T -u 1001:1001 app sh -c './node_modules/.bin/prisma migrate deploy && ./node_modules/.bin/tsx scripts/seed.ts'
  ok "Migrations and idempotent seed verified."
  press_enter
}

db_create_backup_action() {
  create_host_backup || return 1
  press_enter
}

db_verify_latest_backup_action() {
  (cd "$APP_DIR" && ./scripts/restore-test.sh) || return 1
  press_enter
}

show_db_menu() {
  is_valid_app_dir "$APP_DIR" || { err "Portfolio is not installed."; press_enter; return 0; }
  while true; do
    clear
    show_banner
    printf '\n%sDatabase & Backups Menu%s\n' "$C_CHERRY" "$C_RESET"
    printf '  1) 📊  Inspect SQLite DB & Media Storage\n'
    printf '  2) 📤  Create WAL-Safe Backup (./backups/)\n'
    printf '  3) 🧪  Verify Latest Backup Checksum & Integrity\n'
    printf '  4) ♻️   Restore From Backup Archive\n'
    printf '  5) 🔧  Run Prisma Migrate & Idempotent Seed\n'
    printf '  6) ↩️   Back to Main Menu\n'
    printf '  0) 🚪  Exit\n\n'
    local choice=""
    prompt_read "Choose an option [0-6]: " choice
    choice="$(sanitize_input "$choice")"
    case "$choice" in
      1) run_menu_action db_inspect_summary ;;
      2) run_menu_action db_create_backup_action ;;
      3) run_menu_action db_verify_latest_backup_action ;;
      4) run_menu_action db_restore_archive ;;
      5) run_menu_action db_run_migrations_seed ;;
      6) return 0 ;;
      0) exit 0 ;;
      *) printf 'Invalid choice.\n' >&"$PROMPT_FD_OUT"; sleep 1 ;;
    esac
  done
}

# -----------------------------------------------------------------------------
# Core Action 6: Network, SSL & Server Resources Menu
# -----------------------------------------------------------------------------
show_network_menu() {
  is_valid_app_dir "$APP_DIR" && [ -f "$ENV_FILE" ] || { err "Portfolio is not installed."; press_enter; return 0; }
  while true; do
    local cur_dom="" cur_port=""
    cur_dom="$(read_env_var DOMAIN "$ENV_FILE")"
    cur_port="$(read_env_var HOST_PORT "$ENV_FILE")"
    clear
    show_banner
    printf '\n%sNetwork, SSL & Server Resources Menu%s\n' "$C_CHERRY" "$C_RESET"
    printf '  1) 🔒  Issue / Renew Let'\''s Encrypt SSL for %s\n' "${cur_dom:-<unset>}"
    printf '  2) 🧱  Check / Add 2 GB Swapfile (Low-RAM OOM Protection)\n'
    printf '  3) 🧹  Prune Unused Docker Build Cache & Dangling Images\n'
    printf '  4) 🔌  View Active Firewall (UFW) & Listening Ports (%s)\n' "${cur_port:-3000}"
    printf '  5) ↩️   Back to Main Menu\n'
    printf '  0) 🚪  Exit\n\n'

    local choice=""
    prompt_read "Choose an option [0-5]: " choice
    choice="$(sanitize_input "$choice")"
    case "$choice" in
      1)
        if [ -z "$cur_dom" ]; then
          warn "DOMAIN is not configured in .env."
        else
          ensure_port_80_ready_for_nginx
          local ng_conf="/etc/nginx/sites-available/${cur_dom}.conf"
          if [ ! -f "$ng_conf" ]; then
            write_nginx_http_config "$ng_conf" "$cur_dom" "${cur_port:-3000}"
            run_as_root ln -sf "$ng_conf" "/etc/nginx/sites-enabled/${cur_dom}.conf"
            run_as_root rm -f /etc/nginx/sites-enabled/default
            run_as_root nginx -t && run_as_root systemctl enable --now nginx && run_as_root systemctl reload nginx
          fi
          local certbot_args=() dom_item=""
          while IFS= read -r dom_item; do
            [ -n "$dom_item" ] && certbot_args+=(-d "$dom_item")
          done < <(extract_nginx_server_names "$ng_conf")
          if [ "${#certbot_args[@]}" -eq 0 ]; then
            certbot_args=(-d "$cur_dom")
          fi
          local em=""
          em="$(read_env_var SSL_EMAIL "$ENV_FILE")"
          em="${em:-admin@${cur_dom}}"
          log "Running Certbot for ${cur_dom}..."
          local expand_flag=()
          [ "${#certbot_args[@]}" -gt 2 ] && expand_flag=(--expand)
          if run_as_root certbot --nginx "${certbot_args[@]}" "${expand_flag[@]}" --non-interactive --agree-tos --email "$em" --redirect; then
            run_as_root systemctl enable --now certbot.timer >/dev/null 2>&1 || true
            upsert_env_var "APP_URL" "https://${cur_dom}" "$ENV_FILE"
          else
            warn "Certbot failed; verify DNS A record and ports 80/443."
          fi
          run_as_root nginx -t && run_as_root systemctl reload nginx || true
        fi
        press_enter
        ;;
      2)
        ensure_swap_if_low_ram
        press_enter
        ;;
      3)
        log "Pruning unused Docker images & build cache..."
        run_docker image prune -f || true
        run_docker builder prune -f || true
        ok "Docker cleanup complete."
        press_enter
        ;;
      4)
        clear
        if command -v ufw >/dev/null 2>&1; then
          run_as_root ufw status verbose || true
        fi
        printf '\nListening TCP sockets:\n'
        ss -tlnp 2>/dev/null | grep -E ":(22|80|443|${cur_port:-3000})[[:space:]]" || true
        press_enter
        ;;
      5) return 0 ;;
      0) exit 0 ;;
      *) printf 'Invalid choice.\n' >&"$PROMPT_FD_OUT"; sleep 1 ;;
    esac
  done
}

# -----------------------------------------------------------------------------
# Core Action 7: Logs Menu
# -----------------------------------------------------------------------------
follow_app_logs() {
  clear
  printf '%sStreaming live Next.js app container logs (press Ctrl+C to return to Logs Menu)...%s\n\n' "$C_CHERRY" "$C_RESET"
  trap ':' INT
  compose_cmd logs -f --tail=60 app || true
  trap 'handle_interrupt' INT TERM
}

show_logs_menu() {
  while true; do
    clear
    show_banner
    printf '\n%sLogs Menu (Last %s lines)%s\n' "$C_CHERRY" "$LOG_LINES" "$C_RESET"
    printf '  1) 📋  Installer & Deploy Tool Log (%s)\n' "$LOG_FILE"
    printf '  2) 🚀  App Container Logs (Next.js / Prisma)\n'
    printf '  3) 📡  Live Follow App Logs (Ctrl+C to stop)\n'
    printf '  4) 🧠  Redis Cache Container Logs\n'
    printf '  5) 🌐  Nginx Access Log\n'
    printf '  6) ⚠️   Nginx Error Log\n'
    printf '  7) ↩️   Back to Main Menu\n'
    printf '  0) 🚪  Exit\n\n'

    local choice=""
    prompt_read "Choose an option [0-7]: " choice
    choice="$(sanitize_input "$choice")"
    case "$choice" in
      1)
        clear
        if [ -f "$LOG_FILE" ]; then
          run_as_root tail -n "$LOG_LINES" "$LOG_FILE"
        else
          printf 'No installer log yet at %s\n' "$LOG_FILE"
        fi
        press_enter
        ;;
      2)
        clear
        if is_valid_app_dir "$APP_DIR" && [ -f "$ENV_FILE" ]; then
          compose_cmd logs --tail="$LOG_LINES" app || true
        else
          warn "Stack not installed."
        fi
        press_enter
        ;;
      3)
        if is_valid_app_dir "$APP_DIR" && [ -f "$ENV_FILE" ]; then
          follow_app_logs
        else
          warn "Stack not installed."
          press_enter
        fi
        ;;
      4)
        clear
        if is_valid_app_dir "$APP_DIR" && [ -f "$ENV_FILE" ]; then
          compose_cmd logs --tail="$LOG_LINES" redis || true
        else
          warn "Stack not installed."
        fi
        press_enter
        ;;
      5)
        clear
        if [ -f /var/log/nginx/access.log ]; then
          run_as_root tail -n "$LOG_LINES" /var/log/nginx/access.log
        else
          printf 'Nginx access log not found.\n'
        fi
        press_enter
        ;;
      6)
        clear
        if [ -f /var/log/nginx/error.log ]; then
          run_as_root tail -n "$LOG_LINES" /var/log/nginx/error.log
        else
          printf 'Nginx error log not found.\n'
        fi
        press_enter
        ;;
      7) return 0 ;;
      0) exit 0 ;;
      *) printf 'Invalid choice.\n' >&"$PROMPT_FD_OUT"; sleep 1 ;;
    esac
  done
}

# -----------------------------------------------------------------------------
# Core Action 8: System Health & Status
# -----------------------------------------------------------------------------
show_health_status() {
  clear
  show_banner
  printf '\n%sSystem Health & Security Diagnostics%s\n\n' "$C_CHERRY" "$C_RESET"

  printf '%s[1] Containers%s\n' "$C_BOLD" "$C_RESET"
  if is_valid_app_dir "$APP_DIR" && [ -f "$ENV_FILE" ]; then
    compose_cmd ps || true
  else
    printf '  Stack not installed.\n'
  fi

  printf '\n%s[2] Application Health Probes%s\n' "$C_BOLD" "$C_RESET"
  local host_port_val="" dom_val=""
  host_port_val="$(read_env_var HOST_PORT "$ENV_FILE" 2>/dev/null || true)"
  host_port_val="${host_port_val:-3000}"
  dom_val="$(read_env_var DOMAIN "$ENV_FILE" 2>/dev/null || true)"
  printf '  Loopback /api/healthz : %s\n' "$(curl -fsS --max-time 4 "http://127.0.0.1:${host_port_val}/api/healthz" 2>/dev/null || echo 'UNREACHABLE')"
  printf '  Loopback /api/readyz  : %s\n' "$(curl -fsS --max-time 4 "http://127.0.0.1:${host_port_val}/api/readyz" 2>/dev/null || echo 'UNREACHABLE')"
  if [ -n "$dom_val" ]; then
    printf '  HTTPS    /api/readyz  : %s\n' "$(curl -fsS --max-time 6 "https://${dom_val}/api/readyz" 2>/dev/null || echo 'UNREACHABLE / HTTP-only')"
  fi

  printf '\n%s[3] Port Binding Audit (Port %s must ONLY be 127.0.0.1)%s\n' "$C_BOLD" "$host_port_val" "$C_RESET"
  if command -v ss >/dev/null 2>&1; then
    ss -tln | grep -E ":(80|443|${host_port_val})[[:space:]]" || true
  fi

  printf '\n%s[4] Nginx & SSL Certificates%s\n' "$C_BOLD" "$C_RESET"
  if command -v nginx >/dev/null 2>&1; then
    run_as_root nginx -t 2>&1 || true
  fi
  if command -v certbot >/dev/null 2>&1; then
    run_as_root certbot certificates 2>/dev/null | grep -E 'Certificate Name|Domains|Expiry Date' || true
  fi

  printf '\n%s[5] Memory, Swap & Disk%s\n' "$C_BOLD" "$C_RESET"
  free -h
  printf '\n'
  df -h / "$APP_DIR" 2>/dev/null | awk 'NR==1 || !seen[$0]++'
  press_enter
}

# -----------------------------------------------------------------------------
# Core Action 9: Remove Portfolio Stack
# -----------------------------------------------------------------------------
remove_portfolio() {
  is_valid_app_dir "$APP_DIR" || { err "No installation found."; press_enter; return 0; }
  warn "This will stop containers and remove Nginx site config for this portfolio."
  if [ "$(prompt_yes_no "Continue with removal?" "no")" != "yes" ]; then
    log "Removal canceled."
    press_enter
    return 0
  fi

  if [ -f "$ENV_FILE" ] && compose_cmd ps --status running --services 2>/dev/null | grep -qx 'app'; then
    if [ "$(prompt_yes_no "Take one final SQLite + media backup before stopping containers?" "yes")" = "yes" ]; then
      create_host_backup || warn "Final backup failed."
    fi
  fi

  local dom_val=""
  dom_val="$(read_env_var DOMAIN "$ENV_FILE" 2>/dev/null || true)"

  local purge_vols="no"
  purge_vols="$(prompt_yes_no "ALSO permanently delete SQLite database & uploaded media Docker volumes?" "no")"

  if [ -f "$ENV_FILE" ]; then
    if [ "$purge_vols" = "yes" ]; then
      compose_cmd down -v --remove-orphans || true
    else
      compose_cmd down --remove-orphans || true
    fi
  fi

  if [ -n "$dom_val" ]; then
    run_as_root rm -f "/etc/nginx/sites-enabled/${dom_val}.conf" "/etc/nginx/sites-available/${dom_val}.conf"
    if command -v nginx >/dev/null 2>&1 && run_as_root nginx -t >/dev/null 2>&1; then
      run_as_root systemctl reload nginx || true
    fi
  fi

  if [ "$(prompt_yes_no "Remove global command (${GLOBAL_COMMAND_PATH})?" "no")" = "yes" ]; then
    run_as_root rm -f "$GLOBAL_COMMAND_PATH" "$DEPLOY_CONFIG_FILE"
  fi

  ok "Portfolio stack removed."
  press_enter
}

# -----------------------------------------------------------------------------
# Banner & Interactive Main Menu
# -----------------------------------------------------------------------------
show_banner() {
  printf '%s' "$C_CHERRY"
  cat << 'EOF'
╔═══════════════════════════════════════════════════════════════════════════╗
║                                                                           ║
║    ██████╗  ██████╗ ██████╗ ████████╗███████╗ ██████╗ ██╗     ██╗ ██████╗ ║
║    ██╔══██╗██╔═══██╗██╔══██╗╚══██╔══╝██╔════╝██╔═══██╗██║     ██║██╔═══██╗║
║    ██████╔╝██║   ██║██████╔╝   ██║   █████╗  ██║   ██║██║     ██║██║   ██║║
║    ██╔═══╝ ██║   ██║██╔══██╗   ██║   ██╔══╝  ██║   ██║██║     ██║██║   ██║║
║    ██║     ╚██████╔╝██║  ██║   ██║   ██║     ╚██████╔╝███████╗██║╚██████╔╝║
║    ╚═╝      ╚═════╝ ╚═╝  ╚═╝   ╚═╝   ╚═╝      ╚═════╝ ╚══════╝╚═╝ ╚═════╝ ║
║                     P O R T F O L I O   D E P L O Y   T O O L             ║
╚═══════════════════════════════════════════════════════════════════════════╝
EOF
  printf '%s' "$C_RESET"
  local status_line="Not Installed"
  local domain_line="—"
  if is_valid_app_dir "$APP_DIR"; then
    if [ -f "$ENV_FILE" ]; then
      domain_line="$(read_env_var DOMAIN "$ENV_FILE" 2>/dev/null || true)"
      domain_line="${domain_line:-configured}"
      if command -v docker >/dev/null 2>&1 && compose_cmd ps --status running --services 2>/dev/null | grep -qx 'app'; then
        status_line="${C_GREEN}Running${C_RESET}"
      else
        status_line="${C_YELLOW}Stopped${C_RESET}"
      fi
    else
      status_line="${C_YELLOW}Cloned (Run Install)${C_RESET}"
    fi
  fi
  printf '  Version: %s%s%s  |  Dir: %s  |  Domain: %s  |  Status: %b\n' \
    "$C_BOLD" "$SCRIPT_VERSION" "$C_RESET" "${APP_DIR:-<not cloned>}" "$domain_line" "$status_line"
}

show_main_menu() {
  clear
  show_banner
  printf '\n%sPortfolio Deploy Menu%s\n' "$C_CHERRY" "$C_RESET"
  printf '  1) 📥  Install / Reconfigure Portfolio (Docker + Nginx + SSL)\n'
  printf '  2) 🔄  Update from Private GitHub (Backup + Pull + Rebuild)\n'
  printf '  3) ♻️   Restart Containers & Reload Nginx\n'
  printf '  4) ⚙️   Edit Settings (.env)\n'
  printf '  5) 🗃️   Database & Backups\n'
  printf '  6) 🌐  Network, SSL & Server Resources\n'
  printf '  7) 📋  View Logs\n'
  printf '  8) 🩺  System Health & Diagnostics\n'
  printf '  9) 🗑️   Remove Portfolio Stack\n'
  printf '  0) 🚪  Exit\n\n'
}

# -----------------------------------------------------------------------------
# CLI Argument Parsing & Entrypoint
# -----------------------------------------------------------------------------
while [ "$#" -gt 0 ]; do
  case "$1" in
    menu)
      MODE="menu"
      shift
      ;;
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
      [ "$MODE" = "menu" ] && MODE="install"
      shift
      ;;
    --branch|-b)
      TARGET_BRANCH="${2:-}"
      [ -n "$TARGET_BRANCH" ] || fail "--branch requires a branch name (e.g. main or develop)."
      shift 2
      ;;
    --version|-v)
      SKIP_CLEAR_ON_EXIT="1"
      resolve_app_dir
      printf '%s\n' "$SCRIPT_VERSION"
      exit 0
      ;;
    --help|-h)
      cat <<'EOF'
Portfolio Deploy Tool (`portfolio-deploy` / `scripts/ubuntu.sh`)

Usage:
  sudo bash scripts/ubuntu.sh                  Open interactive Deploy Menu (installs `portfolio-deploy`)
  portfolio-deploy                             Launch interactive Deploy Menu from anywhere
  sudo bash scripts/ubuntu.sh install          Direct guided install (Docker + Nginx + Let's Encrypt SSL)
  sudo bash scripts/ubuntu.sh install -y       Non-interactive install reading ./.env
  sudo bash scripts/ubuntu.sh update           Backup SQLite/media, pull Private GitHub, rebuild & verify
  sudo bash scripts/ubuntu.sh update -b dev    Update from a specific branch (e.g. develop)
  portfolio-deploy --version                   Print script/app version
EOF
      exit 0
      ;;
    *)
      fail "Unknown option: $1 (use --help)"
      ;;
  esac
done

main() {
  ensure_sudo
  resolve_app_dir
  ensure_log_file
  init_prompt_io
  ensure_global_command_synced

  case "$MODE" in
    install)
      install_portfolio
      ;;
    update)
      update_portfolio
      ;;
    menu)
      local choice=""
      while true; do
        resolve_app_dir
        show_main_menu
        prompt_read "Choose an option [0-9]: " choice
        choice="$(sanitize_input "$choice")"
        case "$choice" in
          1) run_menu_action install_portfolio ;;
          2) run_menu_action update_portfolio ;;
          3) run_menu_action restart_services ;;
          4) run_menu_action edit_settings_menu ;;
          5) run_menu_action show_db_menu ;;
          6) run_menu_action show_network_menu ;;
          7) run_menu_action show_logs_menu ;;
          8) run_menu_action show_health_status ;;
          9) run_menu_action remove_portfolio ;;
          0) break ;;
          *) printf 'Invalid choice. Select a number from 0 to 9.\n' >&"$PROMPT_FD_OUT"; sleep 1 ;;
        esac
      done
      ;;
  esac
}

main
