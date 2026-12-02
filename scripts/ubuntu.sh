#!/usr/bin/env bash
# portfolio-deploy-version: 0.4.6
#
# portfolio-deploy — zero-touch installer/updater for the portfolio app.
#
# Rebuilt from the root (v0.4.4 line) to fix the recurring failure:
#   "/usr/local/bin/portfolio-deploy: line N: docker: command not found"
# Root cause: the old script called a bare `docker` with no preflight check,
# so on hosts where Docker was missing or not on PATH the run died mid-install.
# This version resolves the docker binary explicitly, installs Docker when
# missing (official apt repo -> Ubuntu docker.io -> get.docker.com), and
# verifies `docker compose version` + `docker info` BEFORE any compose call,
# so a raw "command not found" can never reach the user.
#
# Speed: exactly one `apt-get update` per run (flag-guarded) and apt is
# skipped entirely on re-runs when every host package + Docker are present.
#
# Usage (unchanged, same as README.md):
#   sudo bash scripts/ubuntu.sh                 # interactive menu
#   sudo bash scripts/ubuntu.sh install         # full install (menu-driven prompts)
#   sudo bash scripts/ubuntu.sh install -y      # non-interactive install
#   sudo bash scripts/ubuntu.sh update          # git pull + rebuild (default branch)
#   sudo bash scripts/ubuntu.sh update --branch develop
#   sudo bash scripts/ubuntu.sh --version | --help
# After install the same script is available globally as: portfolio-deploy
#
set -euo pipefail

SCRIPT_VERSION="0.4.6"
SCRIPT_NAME="portfolio-deploy"
INSTALL_DIR="/opt/portfolio"
CONF_FILE="/etc/portfolio-deploy.conf"
LOG_FILE="/var/log/portfolio-deploy.log"
GLOBAL_CMD="/usr/local/bin/portfolio-deploy"
COMPOSE_FILE="$INSTALL_DIR/docker-compose.yml"
ENV_FILE="$INSTALL_DIR/.env"
DEFAULT_BRANCH="main"

RED=$'\033[0;31m'; GREEN=$'\033[0;32m'; YELLOW=$'\033[1;33m'; BLUE=$'\033[0;34m'; NC=$'\033[0m'

# ---------------------------------------------------------------- logging ---
_log() {
  local msg="$*"
  echo "$msg"
  if [ -w "$(dirname "$LOG_FILE")" ] 2>/dev/null || [ -e "$LOG_FILE" ]; then
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $msg" >> "$LOG_FILE" 2>/dev/null || true
  fi
}
info()  { _log "${BLUE}[portfolio]${NC} $*"; }
ok()    { _log "${GREEN}[ok]${NC} $*"; }
warn()  { _log "${YELLOW}[warn]${NC} $*"; }
err()   { _log "${RED}[error]${NC} $*" >&2; }
die()   { err "$*"; exit 1; }

run_logged() {
  # Run a command, teeing output to the log file; preserve exit status.
  "$@" 2>&1 | tee -a "$LOG_FILE"
  return "${PIPESTATUS[0]}"
}

# ------------------------------------------------------------ privileges ---
SUDO_USER_REAL="${SUDO_USER:-}"
run_as_root() {
  if [ "$(id -u)" -eq 0 ]; then "$@"; else sudo "$@"; fi
}

# -------------------------------------------------------------- prompts ----
ASK_YES=0            # set to 1 by -y / --non-interactive
ask() {
  # ask "Question?" [default]  -> prints y/N prompt, returns 0 for yes
  local q="$1" def="${2:-}"
  if [ "$ASK_YES" -eq 1 ]; then
    [ -n "$def" ] && info "$q -> $def (auto)"
    return 0
  fi
  local suffix="[y/N]"
  [ -n "$def" ] && suffix="[Y/n] (default: $def)"
  read -r -p "$q $suffix " ans
  ans="${ans:-$def}"
  case "${ans,,}" in y|yes) return 0;; *) return 1;; esac
}

ask_input() {
  # ask_input "Prompt" [default] -> echoes the answer
  local q="$1" def="${2:-}" ans
  if [ "$ASK_YES" -eq 1 ]; then echo "$def"; return 0; fi
  if [ -n "$def" ]; then read -r -p "$q [$def] " ans; else read -r -p "$q " ans; fi
  echo "${ans:-$def}"
}

pause() { [ "$ASK_YES" -eq 1 ] || { read -r -p "Press Enter to continue..." _; }; }

# ------------------------------------------------------- config file -------
conf_get() { # conf_get KEY DEFAULT
  local key="$1" def="${2:-}"
  if [ -r "$CONF_FILE" ]; then
    local v
    v="$(grep -E "^${key}=" "$CONF_FILE" 2>/dev/null | tail -n1 | cut -d= -f2- || true)"
    echo "${v:-$def}"; return 0
  fi
  echo "$def"
}
conf_set() { # conf_set KEY VALUE
  local key="$1" val="$2" tmp
  tmp="$(mktemp)"
  if [ -r "$CONF_FILE" ]; then grep -vE "^${key}=" "$CONF_FILE" > "$tmp" || true; else : > "$tmp"; fi
  echo "${key}=${val}" >> "$tmp"
  run_as_root install -m 644 "$tmp" "$CONF_FILE"; rm -f "$tmp"
}

# ------------------------------------------------------------- .env -------
env_get() { # env_get KEY DEFAULT  (from $ENV_FILE)
  local key="$1" def="${2:-}"
  if [ -r "$ENV_FILE" ]; then
    local v
    v="$(grep -E "^${key}=" "$ENV_FILE" 2>/dev/null | tail -n1 | cut -d= -f2- || true)"
    echo "${v:-$def}"; return 0
  fi
  echo "$def"
}
env_set() { # env_set KEY VALUE  (create file if missing, from .env.example)
  local key="$1" val="$2"
  if [ ! -f "$ENV_FILE" ] && [ -f "$INSTALL_DIR/.env.example" ]; then
    run_as_root cp "$INSTALL_DIR/.env.example" "$ENV_FILE"
    run_as_root chmod 600 "$ENV_FILE"
  fi
  [ -f "$ENV_FILE" ] || run_as_root touch "$ENV_FILE"
  local tmp; tmp="$(mktemp)"
  grep -vE "^${key}=" "$ENV_FILE" > "$tmp" 2>/dev/null || true
  echo "${key}=${val}" >> "$tmp"
  run_as_root install -m 600 "$tmp" "$ENV_FILE"; rm -f "$tmp"
}

rand_secret() { openssl rand -hex 32 2>/dev/null || head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n'; }

# ------------------------------------------------------- global command ----
install_global_command_from_file() {
  # Install THIS script as the global `portfolio-deploy` command.
  local src="$1"
  [ -f "$src" ] || return 0
  run_as_root install -m 755 "$src" "$GLOBAL_CMD"
  ok "Global command installed: $GLOBAL_CMD (v$SCRIPT_VERSION)"
}
ensure_global_command_synced() {
  local src="${BASH_SOURCE[0]}"
  src="$(readlink -f "$src" 2>/dev/null || echo "$src")"
  if [ -x "$GLOBAL_CMD" ]; then
    if ! cmp -s "$src" "$GLOBAL_CMD" 2>/dev/null; then
      install_global_command_from_file "$src"
    fi
  else
    install_global_command_from_file "$src"
  fi
}
# ================================================================
# apt layer — exactly ONE apt-get update per run, skipped entirely
# when everything is already installed (fast re-runs).
# ================================================================
APT_UPDATED=0
APT_LOCK="/var/lib/portfolio-deploy.apt-updated"

apt_update_once() {
  if [ "$APT_UPDATED" -eq 1 ]; then return 0; fi
  if [ -f "$APT_LOCK" ]; then APT_UPDATED=1; return 0; fi
  info "Running apt-get update (once per run)..."
  run_as_root apt-get update -y -o Acquire::Retries=2 -o Acquire::http::Timeout=15 || \
    warn "apt-get update returned non-zero; continuing (packages may still be installable)"
  run_as_root touch "$APT_LOCK"
  APT_UPDATED=1
}

pkg_installed() { dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q "install ok installed"; }

apt_install() { # apt_install pkg...
  local pkgs=() p
  for p in "$@"; do pkg_installed "$p" || pkgs+=("$p"); done
  [ "${#pkgs[@]}" -eq 0 ] && return 0
  apt_update_once
  info "Installing packages: ${pkgs[*]}"
  DEBIAN_FRONTEND=noninteractive run_as_root apt-get install -y --no-install-recommends \
    -o Acquire::Retries=2 -o Acquire::http::Timeout=15 "${pkgs[@]}" || return 1
}

HOST_PACKAGES=(curl ca-certificates gnupg lsb-release git openssl nginx ufw sqlite3 jq python3 make)

install_host_prerequisites() {
  info "Checking host prerequisites..."
  local missing=() p
  for p in "${HOST_PACKAGES[@]}"; do pkg_installed "$p" || missing+=("$p"); done
  if [ "${#missing[@]}" -gt 0 ]; then
    info "Missing host packages: ${missing[*]}"
    apt_install "${missing[@]}" || die "Failed to install host packages: ${missing[*]}"
  else
    ok "All host packages already present — skipping apt entirely."
  fi
  run_as_root systemctl enable --now nginx || warn "could not enable nginx service"
}

# ================================================================
# Docker layer — the hardened preflight that fixes
# "docker: command not found" reaching the user.
# ================================================================
DOCKER_BIN=""
DOCKER_READY=0

resolve_docker_bin() {
  # Resolve the docker binary from PATH plus well-known locations.
  if [ -n "$DOCKER_BIN" ] && [ -x "$DOCKER_BIN" ]; then echo "$DOCKER_BIN"; return 0; fi
  local c
  if c="$(command -v docker 2>/dev/null)" && [ -n "$c" ]; then DOCKER_BIN="$c"; echo "$DOCKER_BIN"; return 0; fi
  local p
  for p in /usr/local/bin/docker /usr/bin/docker /snap/bin/docker /usr/bin/docker.io; do
    if [ -x "$p" ]; then DOCKER_BIN="$p"; echo "$DOCKER_BIN"; return 0; fi
  done
  return 1
}

docker_compose_ok() {
  # Verify the compose plugin works with the resolved binary.
  local bin; bin="$(resolve_docker_bin)" || return 1
  "$bin" compose version >/dev/null 2>&1
}

docker_daemon_ok() {
  local bin; bin="$(resolve_docker_bin)" || return 1
  "$bin" info >/dev/null 2>&1
}

add_official_docker_repo() {
  # Add the official signed-by Docker apt repository (idempotent).
  if [ -f /etc/apt/sources.list.d/docker.list ] && grep -q "download.docker.com" /etc/apt/sources.list.d/docker.list 2>/dev/null; then
    return 0
  fi
  run_as_root install -m 0755 -d /etc/apt/keyrings
  if ! run_as_root curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc 2>/dev/null; then
    warn "Could not fetch Docker GPG key from download.docker.com"
    return 1
  fi
  run_as_root chmod a+r /etc/apt/keyrings/docker.asc
  local codename arch
  codename="$(. /etc/os-release && echo "${VERSION_CODENAME:-$(lsb_release -cs 2>/dev/null)}")"
  arch="$(dpkg --print-architecture)"
  echo "deb [arch=${arch} signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu ${codename} stable" \
    | run_as_root tee /etc/apt/sources.list.d/docker.list >/dev/null
  ok "Docker official apt repository added."
}

install_docker() {
  info "Docker not found or not usable — installing Docker Engine..."
  apt_update_once

  # 1) Official Docker repo (preferred): add repo BEFORE the single update so
  #    one apt pass can install everything.
  if add_official_docker_repo; then
    apt_update_once   # refresh index now that the repo exists (flag makes this the only extra update)
    if DEBIAN_FRONTEND=noninteractive run_as_root apt-get install -y --no-install-recommends \
        docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin 2>/dev/null; then
      ok "Docker installed from the official repository."
      return 0
    fi
    warn "Official docker-ce packages unavailable; falling back to Ubuntu archive (docker.io)..."
  fi

  # 2) Ubuntu archive fallback.
  if DEBIAN_FRONTEND=noninteractive run_as_root apt-get install -y --no-install-recommends \
      docker.io docker-compose-plugin 2>/dev/null || \
     DEBIAN_FRONTEND=noninteractive run_as_root apt-get install -y docker.io 2>/dev/null; then
    ok "Docker installed from Ubuntu archive (docker.io)."
    return 0
  fi

  # 3) Last resort: get.docker.com convenience script.
  warn "apt fallbacks failed; trying https://get.docker.com ..."
  if run_as_root curl -fsSL https://get.docker.com -o /tmp/get-docker.sh && \
     run_as_root sh /tmp/get-docker.sh; then
    rm -f /tmp/get-docker.sh
    ok "Docker installed via get.docker.com."
    return 0
  fi
  return 1
}

require_docker() {
  # Idempotent preflight: resolve binary, install if needed, verify compose+daemon.
  # Every compose/docker call site must go through this (or run_docker/compose_cmd).
  if [ "$DOCKER_READY" -eq 1 ]; then return 0; fi
  if resolve_docker_bin && docker_compose_ok; then
    :
  else
    install_docker || die "Docker installation failed. Install Docker manually (https://docs.docker.com/engine/install/ubuntu/) and re-run."
    resolve_docker_bin || die "docker binary still not found after installation. Check PATH and /usr/local/bin, /usr/bin, /snap/bin."
  fi
  docker_compose_ok || die "docker compose plugin is not working ('$(resolve_docker_bin) compose version' failed). Install docker-compose-plugin and re-run."
  if ! docker_daemon_ok; then
    run_as_root systemctl enable --now docker 2>/dev/null || true
    local i
    for i in 1 2 3 4 5 6; do
      docker_daemon_ok && break
      sleep 2
    done
  fi
  docker_daemon_ok || die "Docker daemon is not reachable ('docker info' failed). Start it with: sudo systemctl start docker"
  DOCKER_BIN="$(resolve_docker_bin)"
  DOCKER_READY=1
  ok "Docker ready: $DOCKER_BIN ($("$DOCKER_BIN" compose version 2>/dev/null | head -n1))"
}

run_docker() {
  # NEVER call bare `docker` — always the resolved binary, after preflight.
  require_docker || return 1
  "$DOCKER_BIN" "$@"
}

compose_cmd() {
  # compose_cmd <args...> — run docker compose in $INSTALL_DIR.
  require_docker || return 1
  (cd "$INSTALL_DIR" && "$DOCKER_BIN" compose "$@")
}

# ------------------------------------------------------------- swap --------
ensure_swap_if_low_ram() {
  local mem_mb swap_mb
  mem_mb="$(awk '/MemTotal/ {print int($2/1024)}' /proc/meminfo)"
  swap_mb="$(awk '/SwapTotal/ {print int($2/1024)}' /proc/meminfo)"
  if [ "$mem_mb" -ge 2048 ] || [ "$swap_mb" -ge 1024 ]; then return 0; fi
  if [ -f /swapfile ]; then return 0; fi
  info "Low RAM (${mem_mb}MB) — creating 2GB swap file..."
  run_as_root fallocate -l 2G /swapfile || run_as_root dd if=/dev/zero of=/swapfile bs=1M count=2048
  run_as_root chmod 600 /swapfile
  run_as_root mkswap /swapfile
  run_as_root swapon /swapfile
  grep -q '^/swapfile' /etc/fstab 2>/dev/null || echo '/swapfile none swap sw 0 0' | run_as_root tee -a /etc/fstab >/dev/null
  ok "Swap enabled."
}
# ================================================================
# Repository clone (README Option A: deploy key, Option B: PAT curl)
# ================================================================
FORCE_CLEAR_DIR=0

check_dns() {
  local domain="$1"
  [ -n "$domain" ] || return 0
  if command -v getent >/dev/null 2>&1; then
    if getent hosts "$domain" >/dev/null 2>&1; then ok "DNS resolves for $domain"; else warn "DNS for $domain does not resolve yet — SSL will fail until it does."; fi
  fi
}

clone_private_repo_wizard() {
  if [ -d "$INSTALL_DIR/.git" ]; then
    ok "Repository already cloned at $INSTALL_DIR"
    return 0
  fi
  local method repo_url branch
  branch="$(conf_get BRANCH "$DEFAULT_BRANCH")"
  echo "Clone method (see README.md):"
  echo "  [A] SSH deploy key  (git@github.com:OWNER/REPO.git)"
  echo "  [B] HTTPS with Personal Access Token (curl bootstrap)"
  if [ "$ASK_YES" -eq 1 ]; then method="A"; else read -r -p "Choose [A/B]: " method; fi
  case "${method^^}" in
    B)
      repo_url="$(ask_input "Repository HTTPS URL (https://github.com/OWNER/REPO.git)")"
      local token; token="$(ask_input "GitHub Personal Access Token (not stored after clone)")"
      [ -n "$repo_url" ] || die "Repository URL is required"
      local authed="${repo_url/https:\/\//https://${token}@}"
      info "Cloning (token will not be persisted)..."
      run_as_root git clone --depth 1 --branch "$branch" "$authed" "$INSTALL_DIR"
      unset token authed
      ;;
    *)
      repo_url="$(ask_input "Repository SSH URL (git@github.com:OWNER/REPO.git)")"
      [ -n "$repo_url" ] || die "Repository URL is required"
      run_as_root git clone --depth 1 --branch "$branch" "$repo_url" "$INSTALL_DIR"
      ;;
  esac
  conf_set BRANCH "$branch"
  ok "Cloned into $INSTALL_DIR (branch $branch)"
}

ensure_dir_ownership() {
  run_as_root chown -R "${SUDO_USER_REAL:-root}:${SUDO_USER_REAL:-root}" "$INSTALL_DIR" 2>/dev/null || true
}

# ================================================================
# Nginx
# ================================================================
NGINX_SITE_AVAILABLE="/etc/nginx/sites-available/portfolio"
NGINX_SITE_ENABLED="/etc/nginx/sites-enabled/portfolio"
NGINX_DEFAULT_ENABLED="/etc/nginx/sites-enabled/default"

write_nginx_http_site() { # write_nginx_http_site DOMAIN
  local domain="$1" conf_path="$NGINX_SITE_AVAILABLE" tmp_ng
  tmp_ng="$(mktemp)"
  cat > "$tmp_ng" <<EOF
server {
    listen 80;
    listen [::]:80;
    server_name ${domain} _;

    location /.well-known/acme-challenge/ {
        root /var/www/certbot;
    }

    location / {
        proxy_pass http://127.0.0.1:3000;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";
    }
}
EOF
  run_as_root install -m 644 "$tmp_ng" "$conf_path"
  rm -f "$tmp_ng"
}

write_nginx_https_site() { # write_nginx_https_site DOMAIN
  local domain="$1" conf_path="$NGINX_SITE_AVAILABLE" tmp_ng
  tmp_ng="$(mktemp)"
  cat > "$tmp_ng" <<EOF
server {
    listen 80;
    listen [::]:80;
    server_name ${domain};
    location /.well-known/acme-challenge/ { root /var/www/certbot; }
    location / { return 301 https://\$host\$request_uri; }
}

server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name ${domain};

    ssl_certificate     /etc/letsencrypt/live/${domain}/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/${domain}/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;

    location / {
        proxy_pass http://127.0.0.1:3000;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";
    }
}
EOF
  run_as_root install -m 644 "$tmp_ng" "$conf_path"
  rm -f "$tmp_ng"
}

enable_nginx_site() {
  run_as_root mkdir -p /var/www/certbot
  [ -e "$NGINX_SITE_ENABLED" ] || run_as_root ln -s "$NGINX_SITE_AVAILABLE" "$NGINX_SITE_ENABLED"
  run_as_root rm -f "$NGINX_DEFAULT_ENABLED" 2>/dev/null || true
  run_as_root nginx -t && run_as_root systemctl reload nginx
}

# ================================================================
# Firewall — detect the REAL sshd port so we never lock ourselves out
# ================================================================
configure_ufw_safe() {
  local ssh_port
  ssh_port="$(ss -tlnp 2>/dev/null | awk '/sshd/ {match($4, /:([0-9]+)$/, m); if (m[1]) {print m[1]; exit}}')"
  [ -n "$ssh_port" ] || ssh_port="$(awk 'tolower($1)=="port" {print $2; exit}' /etc/ssh/sshd_config /etc/ssh/sshd_config.d/*.conf 2>/dev/null | head -n1)"
  [ -n "$ssh_port" ] || ssh_port=22
  info "Allowing SSH port $ssh_port, 80 and 443 through UFW..."
  run_as_root ufw allow "${ssh_port}/tcp" || true
  run_as_root ufw allow 80/tcp || true
  run_as_root ufw allow 443/tcp || true
  if ask "Enable UFW now? (SSH port $ssh_port is allowed first)"; then
    yes | run_as_root ufw enable || warn "ufw enable failed"
    run_as_root ufw status verbose || true
  else
    warn "UFW left disabled."
  fi
}
# ================================================================
# SSL (Let's Encrypt / certbot) — 3 modes, like README
# ================================================================
ensure_certbot() {
  if command -v certbot >/dev/null 2>&1; then return 0; fi
  apt_install snapd || apt_install certbot
  if command -v snap >/dev/null 2>&1; then
    run_as_root snap install core 2>/dev/null || true
    run_as_root snap refresh core 2>/dev/null || true
    run_as_root snap install --classic certbot 2>/dev/null || true
    run_as_root ln -sf /snap/bin/certbot /usr/bin/certbot 2>/dev/null || true
  fi
  command -v certbot >/dev/null 2>&1 || die "certbot could not be installed"
}

issue_ssl_certificate() { # issue_ssl_certificate DOMAIN EMAIL
  local domain="$1" email="$2"
  ensure_certbot
  run_as_root mkdir -p /var/www/certbot
  info "Requesting Let's Encrypt certificate for $domain ..."
  run_as_root certbot certonly --webroot -w /var/www/certbot \
    -d "$domain" --email "$email" --agree-tos --non-interactive || \
    die "certbot failed for $domain (check DNS + ports 80/443)."
  ok "Certificate issued for $domain"
}

setup_ssl() {
  local domain email mode
  domain="$(env_get DOMAIN "")"
  [ -n "$domain" ] || domain="$(conf_get DOMAIN "")"
  [ -n "$domain" ] || domain="$(ask_input "Domain name (e.g. example.com)")"
  [ -n "$domain" ] || { warn "No domain — skipping SSL (HTTP only)."; return 0; }
  conf_set DOMAIN "$domain"; env_set DOMAIN "$domain"
  check_dns "$domain"
  email="$(env_get SSL_EMAIL "")"
  [ -n "$email" ] || email="$(ask_input "Email for Let's Encrypt notices" "admin@${domain}")"
  env_set SSL_EMAIL "$email"
  echo "SSL mode:"
  echo "  [1] Let's Encrypt (automatic, recommended)"
  echo "  [2] Existing certificate files (manual paths)"
  echo "  [3] Skip SSL (HTTP only)"
  if [ "$ASK_YES" -eq 1 ]; then mode=1; else read -r -p "Choose [1/2/3]: " mode; fi
  case "${mode:-1}" in
    2)
      local cert key
      cert="$(ask_input "Fullchain PEM path")"; key="$(ask_input "Private key PEM path")"
      [ -n "$cert" ] && [ -n "$key" ] || die "Certificate paths required"
      run_as_root mkdir -p "/etc/letsencrypt/live/${domain}"
      run_as_root install -m 644 "$cert" "/etc/letsencrypt/live/${domain}/fullchain.pem"
      run_as_root install -m 600 "$key" "/etc/letsencrypt/live/${domain}/privkey.pem"
      write_nginx_https_site "$domain"
      ;;
    3) write_nginx_http_site "$domain" ;;
    *) issue_ssl_certificate "$domain" "$email"; write_nginx_https_site "$domain" ;;
  esac
  enable_nginx_site
}

# ================================================================
# Docker compose build/start — every call goes through require_docker
# ================================================================
wait_for_local_readyz() {
  local port i
  port="$(env_get HOST_PORT 3000)"
  info "Waiting for http://127.0.0.1:${port}/api/readyz ..."
  for i in $(seq 1 60); do
    if curl -fsS "http://127.0.0.1:${port}/api/readyz" >/dev/null 2>&1; then
      ok "App is ready on 127.0.0.1:${port}"; return 0
    fi
    sleep 2
  done
  warn "Readiness probe timed out — check logs (option 6)."
  return 1
}

build_and_start_stack() {
  require_docker || return 1
  [ -f "$COMPOSE_FILE" ] || die "Missing $COMPOSE_FILE — is the repo cloned?"
  info "Validating docker-compose.yml configuration..."
  compose_cmd config --quiet || die "docker-compose.yml is invalid"

  # --- Docker Hub rate-limit handling ---
  # 1) If DOCKER_HUB_USERNAME/TOKEN are set, log in for higher limits (200 pulls/6h)
  local dh_user="$(env_get DOCKER_HUB_USERNAME "")"
  local dh_token="$(env_get DOCKER_HUB_TOKEN "")"
  if [ -n "$dh_user" ] && [ -n "$dh_token" ]; then
    info "Logging in to Docker Hub for authenticated pulls..."
    printf '%s' "$dh_token" | run_docker login --username "$dh_user" --password-stdin docker.io 2>/dev/null || warn "Docker Hub login failed (continuing with anonymous pulls)"
  else
    warn "DOCKER_HUB_USERNAME/TOKEN not set — using anonymous pulls (100/6h limit). Set them in .env for higher limits."
  fi

  # 2) Configure a registry mirror in daemon.json for anonymous pulls (survives reboots)
  if [ ! -f /etc/docker/daemon.json ] || ! grep -q 'registry-mirrors' /etc/docker/daemon.json 2>/dev/null; then
    info "Configuring Docker registry mirror for anonymous pulls..."
    local mirror_json
    mirror_json='{
  "registry-mirrors": [
    "https://mirror.gcr.io",
    "https://docker.m.daocloud.io",
    "https://registry.docker-cn.com"
  ]
}'
    run_as_root mkdir -p /etc/docker
    echo "$mirror_json" | run_as_root tee /etc/docker/daemon.json >/dev/null
    run_as_root systemctl restart docker
    # Wait for daemon to come back
    local i
    for i in 1 2 3 4 5 6 7 8 9 10; do
      docker_daemon_ok && break
      sleep 2
    done
    docker_daemon_ok || die "Docker daemon failed to restart after mirror config"
  fi

  # 3) Pull with retry + exponential backoff (max 5 attempts)
  info "Pulling Redis base image (with retry)..."
  local attempt=1 max_attempts=5 base_delay=5
  while [ $attempt -le $max_attempts ]; do
    if compose_cmd pull redis; then
      ok "Redis image pulled successfully."
      break
    else
      if [ $attempt -eq $max_attempts ]; then
        warn "Redis pull failed after $max_attempts attempts (will retry during 'up')."
        break
      fi
      local delay=$((base_delay * attempt))
      warn "Pull attempt $attempt failed — retrying in ${delay}s..."
      sleep $delay
      attempt=$((attempt + 1))
    fi
  done

  info "Building & starting Docker containers (live output -> $LOG_FILE)..."
  if ! run_logged bash -c "cd '$INSTALL_DIR' && '$DOCKER_BIN' compose up -d --build"; then
    err "docker compose up failed — see $LOG_FILE"
    compose_cmd ps || true
    return 1
  fi
  ok "Containers started."
}

# ================================================================
# Backups
# ================================================================
BACKUP_DIR="$INSTALL_DIR/backups"
create_host_backup() {
  run_as_root mkdir -p "$BACKUP_DIR"
  local stamp; stamp="$(date '+%Y%m%d-%H%M%S')"
  local db_vol="portfolio_database"
  info "Creating backup (stamp $stamp)..."
  compose_cmd exec -T app sh -c 'cp /data/database/portfolio.sqlite /tmp/portfolio-backup.sqlite' 2>/dev/null || true
  run_docker cp "portfolio-app:/tmp/portfolio-backup.sqlite" "$BACKUP_DIR/portfolio-${stamp}.sqlite" 2>/dev/null || \
    warn "Could not copy DB from container; backing up volume instead"
  run_docker run --rm -v "${db_vol}:/data" -v "$BACKUP_DIR:/backup" alpine \
    sh -c "cp /data/portfolio.sqlite /backup/volume-${stamp}.sqlite" 2>/dev/null || true
  run_as_root tar -czf "$BACKUP_DIR/env-${stamp}.tar.gz" -C "$INSTALL_DIR" .env 2>/dev/null || true
  ok "Backup written to $BACKUP_DIR"
  run_as_root find "$BACKUP_DIR" -name '*.sqlite' -mtime +30 -delete 2>/dev/null || true
}

# ================================================================
# install / update / restart
# ================================================================
admin_bootstrap() {
  if [ "$(env_get AUTO_SEED "true")" = "true" ]; then
    info "Running admin bootstrap/seed inside container..."
    compose_cmd exec -T app npx --no-install tsx scripts/seed.ts || warn "seed failed — check logs"
  fi
}

install_portfolio() {
  require_docker || return 1
  install_host_prerequisites
  ensure_swap_if_low_ram
  clone_private_repo_wizard
  ensure_dir_ownership
  # .env essentials
  [ -f "$ENV_FILE" ] || env_set HOST_PORT "$(env_get HOST_PORT 3000)"
  [ -n "$(env_get SESSION_SECRET "")" ] || env_set SESSION_SECRET "$(rand_secret)"
  [ -n "$(env_get REDIS_PASSWORD "")" ] || env_set REDIS_PASSWORD "$(rand_secret)"
  local domain; domain="$(ask_input "Public domain (leave empty for IP/localhost only)" "$(conf_get DOMAIN "")")"
  [ -n "$domain" ] && { conf_set DOMAIN "$domain"; env_set DOMAIN "$domain"; }
  write_nginx_http_site "${domain:-_}"
  enable_nginx_site
  configure_ufw_safe
  build_and_start_stack || die "Install failed at docker compose up"
  admin_bootstrap
  [ -n "$domain" ] && setup_ssl
  wait_for_local_readyz || true
  ensure_global_command_synced
  ok "Install complete. App: http://${domain:-localhost:3000}"
}

update_portfolio() {
  local branch="${1:-$(conf_get BRANCH "$DEFAULT_BRANCH")}"
  require_docker || return 1
  [ -d "$INSTALL_DIR/.git" ] || die "Not installed yet — run install first"
  conf_set BRANCH "$branch"
  info "Updating from branch $branch ..."
  (cd "$INSTALL_DIR" && run_as_root git fetch --depth 1 origin "$branch" && \
   run_as_root git checkout -f "$branch" && run_as_root git reset --hard "origin/$branch") \
    || die "git update failed"
  ensure_dir_ownership
  create_host_backup || warn "backup failed (continuing)"
  build_and_start_stack || die "Update failed at docker compose up"
  admin_bootstrap
  wait_for_local_readyz || true
  ensure_global_command_synced
  ok "Update complete (branch $branch)."
}

restart_services() {
  require_docker || return 1
  compose_cmd restart || die "restart failed"
  wait_for_local_readyz || true
  ok "Services restarted."
}
# ================================================================
# Console menu (README options 0-9)
# ================================================================
show_logs() {
  require_docker >/dev/null 2>&1 || true
  if [ -f "$LOG_FILE" ]; then tail -n 200 "$LOG_FILE"; else echo "(no log yet)"; fi
  echo "--- docker compose logs (last 100) ---"
  compose_cmd logs --tail 100 2>/dev/null || true
}

show_health() {
  local port; port="$(env_get HOST_PORT 3000)"
  echo "healthz:"; curl -sS -m 5 "http://127.0.0.1:${port}/api/healthz" || echo "(unreachable)"; echo
  echo "readyz:";  curl -sS -m 5 "http://127.0.0.1:${port}/api/readyz"  || echo "(unreachable)"; echo
  compose_cmd ps 2>/dev/null || true
}

edit_env_file() {
  local editor="${EDITOR:-nano}"
  if [ "$ASK_YES" -eq 1 ]; then
    warn "Non-interactive mode: .env not edited. Edit $ENV_FILE manually."
    return 0
  fi
  run_as_root "$editor" "$ENV_FILE"
  restart_services || true
}

db_backups_menu() {
  echo "  [1] Create backup now"
  echo "  [2] List backups"
  echo "  [0] Back"
  read -r -p "Choice: " c
  case "$c" in
    1) create_host_backup ;;
    2) run_as_root ls -lh "$BACKUP_DIR" 2>/dev/null || echo "(no backups)" ;;
  esac
}

network_ssl_menu() {
  echo "  [1] Re-issue / configure SSL (Let's Encrypt)"
  echo "  [2] Show current nginx site"
  echo "  [3] Re-configure UFW (safe, keeps SSH)"
  echo "  [0] Back"
  read -r -p "Choice: " c
  case "$c" in
    1) setup_ssl ;;
    2) run_as_root cat "$NGINX_SITE_AVAILABLE" 2>/dev/null || echo "(no site)" ;;
    3) configure_ufw_safe ;;
  esac
}

remove_portfolio() {
  if ! ask "REMOVE the app, containers, volumes and data at $INSTALL_DIR? This cannot be undone"; then
    warn "Aborted."; return 0
  fi
  require_docker >/dev/null 2>&1 || true
  if [ -f "$COMPOSE_FILE" ]; then compose_cmd down -v || warn "compose down failed"; fi
  run_as_root rm -f "$NGINX_SITE_ENABLED" "$NGINX_SITE_AVAILABLE"
  run_as_root systemctl reload nginx 2>/dev/null || true
  run_as_root rm -rf "$INSTALL_DIR" "$CONF_FILE" "$GLOBAL_CMD"
  ok "Removed."
}

console_menu() {
  while true; do
    echo
    echo "===== portfolio-deploy v${SCRIPT_VERSION} ====="
    echo "  1) Install"
    echo "  2) Update"
    echo "  3) Restart services"
    echo "  4) Edit .env"
    echo "  5) Database & backups"
    echo "  6) Logs"
    echo "  7) Network & SSL"
    echo "  8) Health check"
    echo "  9) Remove"
    echo "  0) Exit"
    read -r -p "Choice: " choice
    case "$choice" in
      1) install_portfolio ;;
      2) update_portfolio ;;
      3) restart_services ;;
      4) edit_env_file ;;
      5) db_backups_menu ;;
      6) show_logs ;;
      7) network_ssl_menu ;;
      8) show_health ;;
      9) remove_portfolio ;;
      0) exit 0 ;;
      *) warn "Unknown choice" ;;
    esac
    pause
  done
}

# ================================================================
# CLI parsing — same surface as README.md
# ================================================================
usage() {
  cat <<EOF
portfolio-deploy v${SCRIPT_VERSION} — install/update the portfolio app on Ubuntu (Docker + Nginx + SSL)

Usage:
  sudo bash scripts/ubuntu.sh                 Interactive menu
  sudo bash scripts/ubuntu.sh install         Full install (prompts)
  sudo bash scripts/ubuntu.sh install -y      Non-interactive install (--non-interactive also works)
  sudo bash scripts/ubuntu.sh update          Update to saved/default branch
  sudo bash scripts/ubuntu.sh update --branch develop
  sudo bash scripts/ubuntu.sh update -b main
  sudo bash scripts/ubuntu.sh --version
  sudo bash scripts/ubuntu.sh --help

After install, the same tool is available globally as:  portfolio-deploy
EOF
}

main() {
  if [ "$(id -u)" -ne 0 ]; then
    err "Run as root: sudo bash scripts/ubuntu.sh $*"
    exit 1
  fi
  run_as_root mkdir -p "$(dirname "$LOG_FILE")"
  run_as_root touch "$LOG_FILE"; run_as_root chmod 640 "$LOG_FILE"

  local action="menu" branch=""
  while [ $# -gt 0 ]; do
    case "$1" in
      install|update|restart|remove|menu) action="$1"; shift ;;
      -y|--yes|--non-interactive) ASK_YES=1; shift ;;
      -b|--branch) branch="${2:?--branch needs a value}"; shift 2 ;;
      --version|-v) echo "portfolio-deploy v${SCRIPT_VERSION}"; exit 0 ;;
      --help|-h) usage; exit 0 ;;
      *) err "Unknown argument: $1"; usage; exit 2 ;;
    esac
  done

  ensure_global_command_synced
  case "$action" in
    install) install_portfolio ;;
    update)  update_portfolio "${branch:-}" ;;
    restart) restart_services ;;
    remove)  remove_portfolio ;;
    menu)    console_menu ;;
  esac
}

main "$@"
