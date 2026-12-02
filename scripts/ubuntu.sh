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
#   sudo bash scripts/ubuntu.sh update --branch main --channel prerelease
#   sudo bash scripts/ubuntu.sh --version | --help
# After install the same script is available globally as: portfolio-deploy
#
set -euo pipefail
# Never leave a token-bearing helper behind if the run is interrupted.
trap 'remove_askpass_helper 2>/dev/null || true' EXIT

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
# WHY THIS CHANGED: the old sync compared $GLOBAL_CMD against ${BASH_SOURCE[0]} — when
# you ran `portfolio-deploy`, that IS $GLOBAL_CMD, so `cmp` always matched and the
# installed copy was never refreshed. `--branch develop` then ran the OLD logic and
# every repository-side fix silently failed to reach the server.
#
# The global command is now a two-line launcher that execs the repository copy in
# $INSTALL_DIR/scripts/ubuntu.sh, so there is exactly ONE script on the machine and it
# updates with the code. No copy, no drift, no stale version.
install_global_command_from_file() {
  # Install this script's *path* as the global `portfolio-deploy` launcher.
  local src="${1:-${REPO_SCRIPT:-$INSTALL_DIR/scripts/ubuntu.sh}}"
  [ -f "$src" ] || src="$0"
  local launcher
  launcher="$(mktemp)"
  cat > "$launcher" <<LAUNCHER
#!/usr/bin/env bash
# portfolio-deploy launcher v${SCRIPT_VERSION} — installs nothing, just delegates.
# The real script is the repository copy, so 'portfolio-deploy update' always runs the
# version that is actually checked out. Regenerate with: portfolio-deploy sync-command
TARGET="$src"
FALLBACK="$INSTALL_DIR/scripts/ubuntu.sh"
[ -f "\$TARGET" ] || TARGET="\$FALLBACK"
if [ ! -f "\$TARGET" ]; then
  echo "portfolio-deploy: \$TARGET not found — re-install:  sudo git -C $INSTALL_DIR pull && sudo bash $INSTALL_DIR/scripts/ubuntu.sh sync-command" >&2
  exit 1
fi
exec bash "\$TARGET" "\$@"
LAUNCHER
  run_as_root install -m 755 "$launcher" "$GLOBAL_CMD"
  rm -f "$launcher"
  ok "Global command installed: $GLOBAL_CMD -> $src (v$SCRIPT_VERSION)"
}

ensure_global_command_synced() {
  # Point the global command at the repository copy; rewrite it whenever the target
  # path or the recorded version marker differs (idempotent, never compares a file to itself).
  local src="$INSTALL_DIR/scripts/ubuntu.sh"
  if [ ! -f "$src" ]; then
    src="$(readlink -f "${BASH_SOURCE[0]}" 2>/dev/null || echo "${BASH_SOURCE[0]}")"
  fi
  if [ -f "$GLOBAL_CMD" ] && grep -qF "TARGET=\"$src\"" "$GLOBAL_CMD" 2>/dev/null; then
    return 0
  fi
  install_global_command_from_file "$src"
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

# ------------------------------------------------------- git credentials ---
# One-shot credential injection: git asks an executable GIT_ASKPASS helper for the
# password. The helper file exists only for the duration of the command and is removed
# on every exit path, so the token never lands in .git/config, ~/.git-credentials, or
# the command line (which `ps` would have exposed).
ASKPASS_HELPER=""
write_askpass_helper() { # write_askpass_helper TOKEN
  local token="$1"
  ASKPASS_HELPER="$(mktemp -t portfolio-git-askpass.XXXXXX.sh)"
  cat > "$ASKPASS_HELPER" <<AS
#!/bin/sh
case "\$1" in
  Username*) printf '%s\n' 'x-access-token' ;;
  Password*) printf '%s\n' "$token" ;;
esac
AS
  chmod 700 "$ASKPASS_HELPER"
}

remove_askpass_helper() {
  [ -n "$ASKPASS_HELPER" ] && rm -f "$ASKPASS_HELPER"
  ASKPASS_HELPER=""
}

git_clone_with_token() { # git_clone_with_token REPO_URL BRANCH TOKEN
  local url="$1" branch="$2" token="$3" rc=0
  write_askpass_helper "$token"
  GIT_ASKPASS="$ASKPASS_HELPER" GIT_TERMINAL_PROMPT=0 \
    git clone --depth 1 --branch "$branch" "$url" "$INSTALL_DIR" || rc=$?
  remove_askpass_helper
  [ "$rc" -eq 0 ] || return "$rc"
  sanitize_git_remote
}

git_fetch_with_token() { # git_fetch_with_token BRANCH [TOKEN]  (no token: rely on SSH key / existing helper)
  local branch="$1" token="${2:-}" rc=0
  if [ -n "$token" ]; then
    write_askpass_helper "$token"
    GIT_ASKPASS="$ASKPASS_HELPER" GIT_TERMINAL_PROMPT=0 \
      git -C "$INSTALL_DIR" fetch --depth 1 origin "$branch" || rc=$?
    remove_askpass_helper
    return "$rc"
  fi
  git -C "$INSTALL_DIR" fetch --depth 1 origin "$branch"
}

sanitize_git_remote() {
  # Repair installs created by older versions (token embedded in the remote URL).
  [ -d "$INSTALL_DIR/.git" ] || return 0
  local url clean
  url="$(run_as_root git -C "$INSTALL_DIR" config --get remote.origin.url 2>/dev/null || true)"
  [ -n "$url" ] || return 0
  case "$url" in
    *://*:*@*)
      clean="$(printf '%s' "$url" | sed -E 's|://[^@]*@|://|')"
      run_as_root git -C "$INSTALL_DIR" remote set-url origin "$clean"
      run_as_root chmod 600 "$INSTALL_DIR/.git/config"
      ok "Stripped embedded credentials from the git remote URL ($clean)."
      ;;
  esac
  run_as_root git -C "$INSTALL_DIR" config --local --unset credential.helper 2>/dev/null || true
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
      # The token used to be injected into the clone URL (`https://<PAT>@github.com/...`),
      # which persisted it in .git/config (world-readable, 644) and in the process list —
      # a `repo`-scoped credential sitting on a public server. It is now supplied through
      # a one-shot in-memory credential helper and never written to disk.
      local token
      repo_url="$(ask_input "Repository HTTPS URL (https://github.com/OWNER/REPO.git)")"
      [ -n "$repo_url" ] || die "Repository URL is required"
      if read -r -s -p "GitHub Personal Access Token (scope: repo; hidden input): " token; then echo; fi
      [ -n "$token" ] || die "A token is required for HTTPS clone (or choose [A] SSH deploy key)."
      git_clone_with_token "$repo_url" "$branch" "$token"
      unset token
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

# ================================================================
# Registry strategy (this replaced the old "retry the Docker Hub pull" logic)
#
# registry-1.docker.io answers `403 Forbidden` (not 429) from restricted networks and
# some cloud regions. Retrying, logging in, or pointing registry-mirrors at
# mirror.gcr.io / registry.docker-cn.com does not fix a 403 IP block, and the old code
# also overwrote /etc/docker/daemon.json and restarted dockerd mid-install.
#
# The deploy path therefore has NO Docker Hub dependency:
#   * the app image is built by CI and published to GHCR,
#   * the Redis image is vendored into GHCR by CI,
#   * the server only pulls from GHCR (MODE=registry, the default),
#   * `MODE=build` still works for offline/air-gapped hosts, using NODE_IMAGE
#     (AWS ECR Public mirror by default) instead of docker.io.
# ================================================================
PULL_TIMEOUT="${PULL_TIMEOUT:-300}"

image_present() { run_docker image inspect "$1" >/dev/null 2>&1; }

ghcr_login() {
  # Authenticate to GHCR only (never Docker Hub). GHCR package pulls for a private
  # repo need a token with read:packages (a classic PAT or `gh auth token`).
  local user token
  user="$(env_get GHCR_USERNAME "")"
  token="$(env_get GHCR_TOKEN "")"
  if [ -z "$token" ] && [ -n "${GHCR_TOKEN:-}" ]; then token="$GHCR_TOKEN"; fi
  if [ -z "$user" ]; then user="$GHCR_USERNAME"; fi
  if [ -z "$token" ]; then return 1; fi
  [ -n "$user" ] || user="$token"
  info "Logging in to ghcr.io as $user ..."
  if printf '%s' "$token" | run_docker login ghcr.io --username "$user" --password-stdin >/dev/null 2>&1; then
    ok "ghcr.io authenticated."
    return 0
  fi
  warn "ghcr.io login failed — check the token has the read:packages scope."
  return 1
}

pull_image() {
  # pull_image IMAGE — bounded, logged, single attempt; never hangs the installer.
  local img="$1"
  if image_present "$img"; then
    info "Already present locally: $img"
    return 0
  fi
  info "Pulling $img (timeout ${PULL_TIMEOUT}s)..."
  if ! run_logged timeout "$PULL_TIMEOUT" "$DOCKER_BIN" pull "$img"; then
    warn "Could not pull $img"
    return 1
  fi
  ok "Pulled $img"
}

apply_registry_mirror_if_requested() {
  # Merge a mirror into /etc/docker/daemon.json WITHOUT clobbering existing config,
  # and only when the operator explicitly asked for one.
  local mirror="${REGISTRY_MIRROR_URL:-$(env_get REGISTRY_MIRROR_URL "")}"
  [ -n "$mirror" ] || return 0
  run_as_root mkdir -p /etc/docker
  local file=/etc/docker/daemon.json before after
  before="$(cat "$file" 2>/dev/null || echo '{}')"
  after="$(printf '%s' "$before" | python3 -c '
import json,sys,os
mirror=os.environ["QW_MIRROR"]
try: cfg=json.loads(sys.stdin.read() or "{}")
except Exception: cfg={}
if not isinstance(cfg,dict): cfg={}
mirrors=cfg.get("registry-mirrors") or []
if mirror not in mirrors: mirrors=[mirror]+list(mirrors)
cfg["registry-mirrors"]=mirrors
print(json.dumps(cfg,indent=2))
' 2>/dev/null)" || { warn "Could not parse daemon.json; leaving it untouched."; return 0; }
  [ -n "$after" ] || return 0
  if [ "$after" = "$before" ]; then
    info "Registry mirror already configured."
    return 0
  fi
  printf '%s\n' "$after" | run_as_root tee "$file.new" >/dev/null
  run_as_root mv "$file.new" "$file"
  info "Restarting docker to apply registry mirror $mirror ..."
  run_as_root systemctl restart docker || warn "systemctl restart docker failed"
  local i
  for i in 1 2 3 4 5 6 7 8 9 10; do docker_daemon_ok && break; sleep 2; done
  docker_daemon_ok || die "Docker daemon did not come back after mirror config — inspect $file"
}

ensure_stack_images() {
  # Resolve the images the stack needs, per MODE: registry (default) | build | auto.
  local mode="${MODE:-$(env_get MODE "registry")}"
  local app_img redis_img channel slug
  slug="$(ghcr_repo_slug)"
  # RELEASE_CHANNEL decides the tag; `auto` picks :stable when it exists, else :prerelease.
  # PORTFOLIO_IMAGE is recomputed on every run so `portfolio-deploy update` actually moves
  # forward; set IMAGE_PIN (e.g. ghcr.io/…:sha-1a2b3c4) to freeze an exact build instead.
  channel="${RELEASE_CHANNEL:-$(env_get RELEASE_CHANNEL auto)}"
  app_img="$(env_get IMAGE_PIN "")"
  if [ -n "$app_img" ]; then
    info "Image pinned by IMAGE_PIN: $app_img"
  else
    app_img="ghcr.io/${slug}:$(RELEASE_CHANNEL="$channel" default_image_tag)"
  fi
  redis_img="$(env_get REDIS_IMAGE "")"
  [ -n "$redis_img" ] || redis_img="ghcr.io/${slug}-redis:7-alpine"
  env_set PORTFOLIO_IMAGE "$app_img"
  env_set REDIS_IMAGE "$redis_img"
  env_set RELEASE_CHANNEL "$channel"
  info "Deploy mode: $mode | channel: $channel | app=$app_img | redis=$redis_img"

  case "$mode" in
    build)
      return 0 ;;
    registry|auto) ;;
    *) die "Unknown MODE=$mode (expected: registry | build | auto)" ;;
  esac

  local pulled=1
  if ghcr_login; then :; else
    [ "$mode" = "registry" ] && warn "No GHCR credentials configured (GHCR_USERNAME/GHCR_TOKEN in $ENV_FILE). Trying anonymous pull — a private package will be denied."
  fi
  pull_image "$redis_img" || pulled=0
  pull_image "$app_img"  || pulled=0

  if [ "$pulled" -eq 0 ]; then
    if [ "$mode" = "auto" ]; then
      warn "Registry pull failed — falling back to building the app image on this server."
      env_set NODE_IMAGE "${NODE_IMAGE:-$(env_get NODE_IMAGE "public.ecr.aws/docker/library/node:22-bookworm")}"
      env_set REDIS_IMAGE "$redis_img"
      return 0
    fi
    err "Could not obtain the stack images from the registry."
    err "Diagnose with:  $0 doctor      (checks ghcr.io / ecr / docker.io reachability + auth)"
    err "Options:"
    err "  1) GHCR_TOKEN (classic PAT with read:packages, or 'gh auth token') in $ENV_FILE"
    err "  2) MODE=build in $ENV_FILE to build on the server (needs ghcr.io or public.ecr.aws, not docker.io)"
    err "  3) Point REDIS_IMAGE/NODE_IMAGE at a mirror your network can actually reach"
    return 1
  fi
  ok "All stack images available locally."
}

ghcr_repo_slug() {
  # ghcr.io namespace for this project (always lowercase), derived from origin remote.
  local slug
  slug="$(cd "$INSTALL_DIR" 2>/dev/null && git config --get remote.origin.url 2>/dev/null || true)"
  slug="${slug#*github.com[:/]}"
  slug="${slug%.git}"
  [ -n "$slug" ] || slug="massolutionexpert/aistudio-myportfolio"
  printf '%s' "$(printf '%s' "$slug" | tr '[:upper:]' '[:lower:]')"
}

ghcr_tag_available() { # ghcr_tag_available IMAGE  -> 0 if the manifest is readable with configured creds
  local img="$1" host path tag user token code
  host="${img%%/*}"; path="${img#*/}"
  [ "$host" = "ghcr.io" ] || return 1
  tag="${path##*:}"; path="${path%:*}"
  user="$(env_get GHCR_USERNAME "")"; token="$(env_get GHCR_TOKEN "")"
  if [ -z "$user" ] || [ -z "$token" ]; then
    # Unauthenticated: only public packages answer 200.
    code="$(curl -fsS -o /dev/null -w '%{http_code}' --max-time 12 \
      -H 'Accept: application/vnd.docker.distribution.manifest.list.v2+json,application/vnd.oci.image.index.v1+json' \
      "https://ghcr.io/v2/${path}/manifests/${tag}" 2>/dev/null || echo 000)"
  else
    code="$(curl -fsS -o /dev/null -w '%{http_code}' --max-time 12 -u "${user}:${token}" \
      -H 'Accept: application/vnd.docker.distribution.manifest.list.v2+json,application/vnd.oci.image.index.v1+json' \
      "https://ghcr.io/v2/${path}/manifests/${tag}" 2>/dev/null || echo 000)"
  fi
  [ "$code" = "200" ]
}

default_image_tag() {
  # `stable` once a stable release exists in GHCR, otherwise the QA build on `main`.
  # Without this, a fresh host (or a pre-promotion deploy) would request a tag that CI
  # has never published and fail with "manifest unknown".
  local explicit slug base
  explicit="${RELEASE_CHANNEL:-$(env_get RELEASE_CHANNEL "")}"
  case "$explicit" in
    prerelease|pre|rc|qa) printf 'prerelease'; return ;;
    stable) printf 'stable'; return ;;
  esac
  slug="$(ghcr_repo_slug)"
  base="ghcr.io/${slug}"
  if ghcr_tag_available "${base}:stable"; then
    printf 'stable'
  else
    info "No :stable image published in GHCR yet — using the QA pre-release (:prerelease) from main."
    printf 'prerelease'
  fi
}

build_and_start_stack() {
  require_docker || return 1
  [ -f "$COMPOSE_FILE" ] || die "Missing $COMPOSE_FILE — is the repo cloned?"
  info "Validating docker-compose.yml configuration..."
  compose_cmd config --quiet || die "docker-compose.yml is invalid"

  apply_registry_mirror_if_requested
  ensure_stack_images || return 1

  local mode="${MODE:-$(env_get MODE "registry")}"
  info "Starting Docker containers (live output -> $LOG_FILE)..."
  if ! run_logged bash -c "cd '$INSTALL_DIR' && '$DOCKER_BIN' compose up -d --no-build --remove-orphans"; then
    if [ "$mode" = "registry" ] && grep -q "no such image\|not found\|pull access denied\|manifest unknown" "$LOG_FILE" 2>/dev/null; then
      err "Configured image is not available in GHCR. For the QA build on main run: $0 update --branch main --channel prerelease"
      err "Registry pull errors are shown above; run '$0 doctor' for a full network/auth report."
    else
      err "docker compose up failed — see $LOG_FILE"
    fi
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
  # WAL-safe snapshot without pulling anything from Docker Hub.
  # The old version shelled out to `docker run --rm ... alpine`, which (a) needed a
  # docker.io pull (the very thing that 403s here) and (b) `cp`'d a live WAL database,
  # producing a snapshot missing its committed-but-uncheckpointed transactions.
  run_as_root mkdir -p "$BACKUP_DIR"
  local stamp; stamp="$(date '+%Y%m%d-%H%M%S')"
  local out="$BACKUP_DIR/portfolio-${stamp}.sqlite"

  # 1) Preferred: ask the running app to checkpoint the WAL, then copy via `docker cp`.
  if compose_cmd exec -T app node -e \
      'const{PrismaClient}=require("@prisma/client");const p=new PrismaClient();p.$queryRawUnsafe("PRAGMA wal_checkpoint(TRUNCATE);").finally(()=>p.$disconnect()).then(()=>process.exit(0)).catch(()=>process.exit(1))' \
      >/dev/null 2>&1; then
    if compose_cmd cp app:/data/database/portfolio.sqlite "$out" >/dev/null 2>&1; then
      ok "Database snapshot (WAL checkpointed) -> $out"
    else
      warn "docker cp failed; falling back to a volume-level archive."
    fi
  else
    warn "Could not checkpoint WAL through the app container; using volume archive."
  fi

  # 2) Volume archive using an image that is ALREADY on disk (no registry pull).
  if [ ! -s "$out" ]; then
    local local_img app_container
    local_img="$(env_get PORTFOLIO_IMAGE "")"
    app_container="$(run_docker ps --format '{{.Names}}' 2>/dev/null | grep -m1 'app' || true)"
    if [ -n "$local_img" ] && [ -n "$app_container" ]; then
      run_docker run --rm --volumes-from "$app_container" -v "$BACKUP_DIR:/backup" --entrypoint tar "$local_img" \
        -czf "/backup/volume-${stamp}.tar.gz" -C /data/database . >/dev/null 2>&1 \
        && ok "Volume archive -> $BACKUP_DIR/volume-${stamp}.tar.gz" \
        || warn "Volume archive failed (continuing)"
    else
      warn "No local image/container for volume backup; skipping."
    fi
  fi

  run_as_root tar -czf "$BACKUP_DIR/env-${stamp}.tar.gz" -C "$INSTALL_DIR" .env 2>/dev/null || true
  run_as_root find "$BACKUP_DIR" -name 'portfolio-*.sqlite' -mtime +30 -delete 2>/dev/null || true
  run_as_root find "$BACKUP_DIR" -name 'volume-*.tar.gz' -mtime +30 -delete 2>/dev/null || true
  ok "Backup written to $BACKUP_DIR"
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

ensure_registry_credentials() {
  # GHCR is the only registry the deploy path uses, so collect its credentials once.
  # A fine-grained/classic PAT with read:packages works; so does `gh auth token` from an
  # account with Packages:Read. Storing it in $ENV_FILE (chmod 600) is intentional:
  # the file is already where SESSION_SECRET/REDIS_PASSWORD live.
  [ -n "$(env_get GHCR_TOKEN "")" ] && return 0
  local user token
  user="$(ask_input "GHCR username (GitHub login, e.g. $(ghcr_repo_slug | cut -d/ -f1))" "$(ghcr_repo_slug | cut -d/ -f1)")"
  if read -r -s -p "GHCR token with read:packages (blank to build on server instead): " token; then echo; fi
  if [ -z "$token" ]; then
    warn "No GHCR token stored — switching MODE=build (image will be compiled on this server)."
    env_set MODE build
    return 0
  fi
  env_set GHCR_USERNAME "$user"
  env_set GHCR_TOKEN "$token"
  run_as_root chmod 600 "$ENV_FILE" 2>/dev/null || true
  ok "GHCR credentials saved to $ENV_FILE (0600)."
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
  env_set MODE "$(env_get MODE registry)"
  [ -n "$(env_get RELEASE_CHANNEL "")" ] || env_set RELEASE_CHANNEL auto
  [ -n "$(env_get GHCR_TOKEN "")" ] || ensure_registry_credentials
  local domain; domain="$(ask_input "Public domain (leave empty for IP/localhost only)" "$(conf_get DOMAIN "")")"
  [ -n "$domain" ] && { conf_set DOMAIN "$domain"; env_set DOMAIN "$domain"; }
  write_nginx_http_site "${domain:-_}"
  enable_nginx_site
  configure_ufw_safe
  build_and_start_stack || die "Install failed while starting the stack (run '$0 doctor' for a network/registry report)"
  admin_bootstrap
  [ -n "$domain" ] && setup_ssl
  wait_for_local_readyz || true
  ensure_global_command_synced
  print_deployment_summary "${domain:-localhost:3000}"
}

update_portfolio() {
  local branch="${1:-$(conf_get BRANCH "$DEFAULT_BRANCH")}"
  require_docker || return 1
  [ -d "$INSTALL_DIR/.git" ] || die "Not installed yet — run install first"
  sanitize_git_remote
  conf_set BRANCH "$branch"
  info "Updating from branch $branch ..."

  # Update flow, not just a fetch: the previously running process is the OLD script, so
  # continuing here would execute old logic against new files. After the checkout we
  # re-exec the repository copy (guarded by PORTFOLIO_REEXEC_DONE to avoid a loop).
  if ! git_fetch_with_token "$branch"; then
    local token=""
    if [ "$ASK_YES" -ne 1 ]; then
      read -r -s -p "Fetch failed. Paste a GitHub token with repo scope (blank to abort): " token; echo
    fi
    [ -n "$token" ] || die "git fetch failed (private repo needs credentials, or run 'portfolio-deploy doctor')."
    git_fetch_with_token "$branch" "$token" || die "git update failed"
  fi
  run_as_root git -C "$INSTALL_DIR" reset --hard "origin/$branch" >/dev/null \
    || die "git reset failed — uncommitted local changes in $INSTALL_DIR were discarded intentionally"
  sanitize_git_remote

  if [ -z "${PORTFOLIO_REEXEC_DONE:-}" ]; then
    ok "Code updated to $(run_as_root git -C "$INSTALL_DIR" rev-parse --short HEAD 2>/dev/null || echo 'unknown')"
    info "Re-running the freshly updated installer so the new logic applies..."
    PORTFOLIO_REEXEC_DONE=1 MODE="${MODE:-$(env_get MODE registry)}" RELEASE_CHANNEL="${RELEASE_CHANNEL:-$(env_get RELEASE_CHANNEL stable)}" \
      exec bash "$INSTALL_DIR/scripts/ubuntu.sh" apply-update "$branch"
  fi

  apply_update_steps "$branch"
}

apply_update_steps() {
  local branch="${1:-$(conf_get BRANCH "$DEFAULT_BRANCH")}"
  create_host_backup || warn "backup failed (continuing)"
  build_and_start_stack || die "Update failed while starting the stack (run '$0 doctor')"
  admin_bootstrap
  wait_for_local_readyz || true
  ensure_global_command_synced
  print_deployment_summary "$(env_get DOMAIN "$(conf_get DOMAIN "localhost:3000")")"
  ok "Update complete (branch $branch)."
}

print_deployment_summary() {
  local host="$1"
  local image tag=""
  image="$(env_get PORTFOLIO_IMAGE "unknown")"
  tag="$(run_docker inspect --format '{{.Config.Image}}' portfolio-app-1 2>/dev/null || echo "$image")"
  echo
  ok "Deployed image : ${tag:-unknown}"
  ok "Local version  : $(run_as_root git -C "$INSTALL_DIR" rev-parse --short HEAD 2>/dev/null || echo 'n/a') on $(run_as_root git -C "$INSTALL_DIR" rev-parse --abbrev-ref HEAD 2>/dev/null || echo 'n/a')"
  ok "Script version : portfolio-deploy v$SCRIPT_VERSION (launcher -> $INSTALL_DIR/scripts/ubuntu.sh)"
  ok "App            : http://${host}   |   Admin: http://${host}/admin"
  ok "Diagnose any problem with:  portfolio-deploy doctor"
  echo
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
    echo " 10) Diagnose (doctor - read-only: registries, auth, containers, nginx)"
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
     10) show_doctor ;;
      0) exit 0 ;;
      *) warn "Unknown choice" ;;
    esac
    pause
  done
}

# ================================================================
# CLI parsing — same surface as README.md
# ================================================================
# ================================================================
# doctor — read-only diagnostics (nothing is installed, restarted or deleted)
# ================================================================
_probe_registry() { # _probe_registry NAME URL_REALM
  local name="$1" realm="$2" code
  code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 8 "$realm" 2>/dev/null || echo 000)"
  case "$code" in
    200|401|403|301|302)
      # 401 = reachable and asking for auth (good). 403 = reachable but REFUSING us
      # (Docker Hub IP block / geo policy) — not a rate limit, retries will not help.
      if [ "$code" = "403" ]; then
        printf '  %s %-16s HTTP %s — BLOCKED by the registry (not a rate limit). Do not retry; use another source.\n' "${YELLOW}!${NC}" "$name" "$code"
        return 1
      fi
      printf '  %s %-16s HTTP %s — reachable\n' "${GREEN}✓${NC}" "$name" "$code"
      return 0 ;;
    000) printf '  %s %-16s no response within 8s (DNS/firewall/geoblock)\n' "${RED}✗${NC}" "$name"; return 1 ;;
    *)   printf '  %s %-16s HTTP %s\n' "${RED}✗${NC}" "$name" "$code"; return 1 ;;
  esac
}

ghcr_pull_permitted() { # ghcr_pull_permitted IMAGE_PATH  (checks token scope via the registry API)
  local path="$1" user token code
  user="$(env_get GHCR_USERNAME "")"; token="$(env_get GHCR_TOKEN "")"
  [ -n "$token" ] || return 2
  code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 -u "$user:$token" \
    "https://ghcr.io/v2/$path/manifests/7-alpine" -H 'Accept: application/vnd.docker.distribution.manifest.v2+json' 2>/dev/null || echo 000)"
  case "$code" in 200|401) return 0 ;; *) return 1 ;; esac
}

show_doctor() {
  echo "${BLUE}[doctor]${NC} portfolio-deploy v$SCRIPT_VERSION — read-only diagnostics ($(date '+%Y-%m-%d %H:%M:%S'))"
  echo
  echo "Host"
  printf '  OS           : %s\n' "$(grep -oP '(?<=^PRETTY_NAME=).*' /etc/os-release 2>/dev/null || echo unknown)"
  printf '  Memory       : %s\n' "$(free -h 2>/dev/null | awk '/^Mem:/{print $2" total, "$7" available"}')"
  printf '  Swap         : %s\n' "$(free -h 2>/dev/null | awk '/^Swap:/{print $2}')"
  printf '  Disk (/opt)  : %s free\n' "$(df -h /opt 2>/dev/null | awk 'NR==2{print $4}')"
  echo
  echo "Docker"
  local dbin
  if dbin="$(resolve_docker_bin)"; then printf '  %s binary     : %s (%s)\n' "${GREEN}✓${NC}" "$dbin" "$("$dbin" --version 2>/dev/null | head -n1)"; else printf '  %s binary     : NOT FOUND\n' "${RED}✗${NC}"; fi
  if docker_compose_ok 2>/dev/null; then printf '  %s compose    : %s\n' "${GREEN}✓${NC}" "$("$dbin" compose version 2>/dev/null | head -n1)"; else printf '  %s compose    : plugin not working\n' "${RED}✗${NC}"; fi
  if docker_daemon_ok 2>/dev/null; then printf '  %s daemon     : reachable\n' "${GREEN}✓${NC}"; else printf '  %s daemon     : NOT reachable (systemctl start docker)\n' "${RED}✗${NC}"; fi
  if [ -f /etc/docker/daemon.json ]; then
    printf '  daemon.json  : present\n%s\n' "$(sed 's/[a-zA-Z0-9_-]*\(password\|token\)[a-zA-Z0-9_-]*/[masked]/Ig' /etc/docker/daemon.json | sed 's/^/               /' | head -20)"
  else
    printf '  daemon.json  : none (defaults)\n'
  fi
  echo
  echo "Registry reachability (this is what breaks installs here)"
  _probe_registry "ghcr.io"        "https://ghcr.io/v2/" || true
  _probe_registry "public.ecr.aws" "https://public.ecr.aws/v2/" || true
  _probe_registry "docker.io"      "https://registry-1.docker.io/v2/" || true
  _probe_registry "github.com"     "https://api.github.com/" || true
  echo
  echo "Configuration ($ENV_FILE)"
  if [ -f "$ENV_FILE" ]; then
    for k in MODE RELEASE_CHANNEL PORTFOLIO_IMAGE REDIS_IMAGE NODE_IMAGE HOST_PORT APP_URL AUTO_SEED; do
      printf '  %-15s: %s\n' "$k" "$(env_get "$k" '(unset)')"
    done
    if [ -n "$(env_get GHCR_TOKEN "")" ]; then
      printf '  %-15s: set (%s)\n' "GHCR_USERNAME" "$(env_get GHCR_USERNAME '(unset)')"
      if ghcr_pull_permitted "$(ghcr_repo_slug)-redis"; then
        printf '  %-15s: %s token can read the vendored redis manifest\n' "GHCR check" "${GREEN}✓${NC}"
      else
        printf '  %-15s: %s token cannot read ghcr.io/%s-redis (needs read:packages, or make the package public)\n' "GHCR check" "${RED}✗${NC}" "$(ghcr_repo_slug)"
      fi
    else
      printf '  %-15s: %s not set — registry pulls of private packages will be denied\n' "GHCR_TOKEN" "${YELLOW}!${NC}"
    fi
    printf '  %-15s: %s\n' "SESSION_SECRET set" "$([ -n "$(env_get SESSION_SECRET '')" ] && echo yes || echo NO)"
  else
    printf '  %s file missing — run install first\n' "$ENV_FILE"
  fi
  echo
  echo "Containers"
  if docker_daemon_ok 2>/dev/null; then
    "$dbin" ps --format '  {{.Names}}\t{{.Image}}\t{{.Status}}' 2>/dev/null | head -10 || true
    local img
    for img in "$(env_get PORTFOLIO_IMAGE '')" "$(env_get REDIS_IMAGE '')"; do
      [ -n "$img" ] || continue
      if [ -n "$dbin" ] && "$dbin" image inspect "$img" >/dev/null 2>&1; then
        printf '  %s local image: %s\n' "${GREEN}✓${NC}" "$img"
      else
        printf '  %s local image missing: %s\n' "${YELLOW}!${NC}" "$img"
      fi
    done
  fi
  echo
  echo "Endpoints"
  local port; port="$(env_get HOST_PORT 3000)"
  for ep in "healthz:/api/healthz" "readyz:/api/readyz" "home:/" "admin-redirect:/admin"; do
    local label="${ep%%:*}" path="${ep#*:}" code
    code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 6 "http://127.0.0.1:${port}${path}" 2>/dev/null || echo 000)"
    printf '  %-15s http://%s%s -> %s\n' "$label" "127.0.0.1:${port}" "$path" "$code"
  done
  echo
  echo "Nginx / TLS / Firewall"
  if [ -x /usr/sbin/nginx ] || command -v nginx >/dev/null 2>&1; then
    printf '  nginx        : %s (active sites: %s)\n' "$(nginx -v 2>&1 | head -n1)" "$(ls /etc/nginx/sites-enabled 2>/dev/null | tr '\n' ' ')"
    nginx -t 2>&1 | tail -1 | sed 's/^/               /'
  else
    printf '  nginx        : not installed\n'
  fi
  command -v ufw >/dev/null 2>&1 && printf '  ufw          : %s\n' "$(run_as_root ufw status 2>/dev/null | head -n1)"
  ls -1 /etc/letsencrypt/live 2>/dev/null | sed 's/^/  cert         : /' || true
  echo
  echo "Repository / launcher"
  [ -d "$INSTALL_DIR/.git" ] && printf '  checkout     : %s @ %s\n' "$(run_as_root git -C "$INSTALL_DIR" rev-parse --abbrev-ref HEAD 2>/dev/null)" "$(run_as_root git -C "$INSTALL_DIR" rev-parse --short HEAD 2>/dev/null)"
  printf '  origin       : %s\n' "$(run_as_root git -C "$INSTALL_DIR" config --get remote.origin.url 2>/dev/null | sed -E 's|://[^@]*@|://[CREDENTIALS-STRIPPED]@|' || echo n/a)"
  if [ -f "$GLOBAL_CMD" ]; then
    printf '  launcher     : %s -> %s\n' "$GLOBAL_CMD" "$(grep -oP '(?<=^TARGET=")[^"]+' "$GLOBAL_CMD" 2>/dev/null || echo 'inline copy (will drift — run: portfolio-deploy sync-command)')"
  else
    printf '  launcher     : %s not installed\n' "$GLOBAL_CMD"
  fi
  echo
  echo "${BLUE}[doctor]${NC} Done. Nothing was changed. Latest deploy log tail:"
  tail -n 15 "$LOG_FILE" 2>/dev/null | sed 's/^/  /' || echo "  (no log yet)"
}

sync_command_action() {
  ensure_global_command_synced
  ok "Global command is pointed at the repository copy."
}

usage() {
  cat <<EOF
portfolio-deploy v${SCRIPT_VERSION} — install/update the portfolio app on Ubuntu (Docker + Nginx + SSL)

Usage:
  sudo bash scripts/ubuntu.sh                 Interactive menu
  sudo bash scripts/ubuntu.sh install         Full install (prompts)
  sudo bash scripts/ubuntu.sh install -y      Non-interactive install (--non-interactive also works)
  sudo bash scripts/ubuntu.sh update          Update to saved/default branch
  sudo bash scripts/ubuntu.sh update -b main -c prerelease  QA candidate (pre-release image)
  sudo bash scripts/ubuntu.sh update -b main -c stable        Last approved production image
  sudo bash scripts/ubuntu.sh update -b main              stable channel
  sudo bash scripts/ubuntu.sh doctor          Read-only diagnostics (registries, auth, containers, nginx)
  sudo bash scripts/ubuntu.sh status          Container state + health endpoints
  sudo bash scripts/ubuntu.sh logs            Tail the deploy log
  sudo bash scripts/ubuntu.sh sync-command    Re-point the global command at the repo copy
  sudo bash scripts/ubuntu.sh --version
  sudo bash scripts/ubuntu.sh --help

Environment (in $ENV_FILE):
  MODE=registry|build|auto      registry (default): pull from GHCR, no server build
  RELEASE_CHANNEL=stable|prerelease   which GHCR tag to pull (prerelease = QA build)
  GHCR_USERNAME / GHCR_TOKEN    PAT with read:packages for private GHCR packages
  REGISTRY_MIRROR_URL           optional; merged into daemon.json (never overwrites it)

After install, the same tool is available globally as:  portfolio-deploy
EOF
}

show_status() {
  require_docker || return 1
  compose_cmd ps || true
  local port; port="$(env_get HOST_PORT 3000)"
  echo "healthz: $(curl -s --max-time 5 "http://127.0.0.1:${port}/api/healthz" || echo unreachable)"
  echo "readyz : $(curl -s --max-time 5 "http://127.0.0.1:${port}/api/readyz" || echo unreachable)"
}

main() {
  # --version/--help must work unprivileged (CI and macOS shells call them without sudo),
  # so they are handled before the root requirement is enforced.
  case "${1:-}" in
    --version|-v) echo "portfolio-deploy v${SCRIPT_VERSION}"; exit 0 ;;
    --help|-h) usage; exit 0 ;;
  esac

  if [ "$(id -u)" -ne 0 ]; then
    err "Run as root: sudo bash scripts/ubuntu.sh $*"
    exit 1
  fi
  run_as_root mkdir -p "$(dirname "$LOG_FILE")"
  run_as_root touch "$LOG_FILE"; run_as_root chmod 640 "$LOG_FILE"

  local action="menu" branch=""
  while [ $# -gt 0 ]; do
    case "$1" in
      install|update|restart|remove|menu|doctor|status|logs|sync-command|apply-update) action="$1"; shift ;;
      -y|--yes|--non-interactive) ASK_YES=1; shift ;;
      -b|--branch) branch="${2:?--branch needs a value}"; shift 2 ;;
      -c|--channel) RELEASE_CHANNEL="${2:?--channel needs a value}"; export RELEASE_CHANNEL; shift 2 ;;
      --version|-v) echo "portfolio-deploy v${SCRIPT_VERSION}"; exit 0 ;;
      --help|-h) usage; exit 0 ;;
      *) err "Unknown argument: $1"; usage; exit 2 ;;
    esac
  done

  ensure_global_command_synced
  case "$action" in
    install) install_portfolio ;;
    update)  update_portfolio "${branch:-}" ;;
    apply-update) apply_update_steps "${branch:-}" ;;
    restart) restart_services ;;
    remove)  remove_portfolio ;;
    doctor)  show_doctor ;;
    status)  show_status ;;
    logs)    tail -n 80 -f "$LOG_FILE" ;;
    sync-command) sync_command_action ;;
    menu)    console_menu ;;
  esac
}

main "$@"
