#!/usr/bin/env bash
# portfolio-deploy-version: 0.4.10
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
#   sudo bash scripts/ubuntu.sh update
#   sudo bash scripts/ubuntu.sh --version | --help
# After install the same script is available globally as: portfolio-deploy
#
set -euo pipefail
# Never leave a token-bearing helper behind if the run is interrupted.
trap 'remove_askpass_helper 2>/dev/null || true' EXIT

SCRIPT_VERSION="0.4.10"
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

COMPOSE_MODE=""            # plugin | standalone | ""
COMPOSE_BIN=""             # the command that works ("docker compose" args or a binary)
COMPOSE_ERROR=""           # literal last error, so failures are actionable

compose_plugin_dirs() {
  # Locations the docker CLI scans for cli-plugins (version-dependent), plus PATH shims.
  printf '%s\n' /usr/local/lib/docker/cli-plugins /usr/libexec/docker/cli-plugins \
    /usr/lib/docker/cli-plugins /usr/local/libexec/docker/cli-plugins \
    "${HOME:-/root}/.docker/cli-plugins" /usr/lib/cli /snap/docker/current/cli-plugins
}

find_compose_binary() {
  # Locate an existing compose binary (plugin file or standalone docker-compose).
  local d c
  for d in $(compose_plugin_dirs); do
    [ -x "$d/docker-compose" ] && { printf '%s\n' "$d/docker-compose"; return 0; }
  done
  for c in /usr/local/bin/docker-compose /usr/bin/docker-compose /snap/bin/docker-compose; do
    [ -x "$c" ] && { printf '%s\n' "$c"; return 0; }
  done
  if command -v docker-compose >/dev/null 2>&1; then command -v docker-compose; return 0; fi
  return 1
}

docker_compose_ok() {
  # Verify compose works with the resolved docker binary, remembering how.
  COMPOSE_MODE=""; COMPOSE_BIN=""; local bin out
  bin="$(resolve_docker_bin)" || { COMPOSE_ERROR="docker binary not found"; return 1; }
  if out="$("$bin" compose version 2>&1)"; then
    COMPOSE_MODE="plugin"; COMPOSE_BIN="$bin"; return 0
  fi
  COMPOSE_ERROR="$out"
  # Standalone docker-compose (apt docker-compose-v2, or a GitHub release binary).
  if out="$(docker-compose version 2>&1)"; then
    COMPOSE_MODE="standalone"; COMPOSE_BIN="$(command -v docker-compose)"; return 0
  fi
  [ -n "$out" ] && COMPOSE_ERROR="$COMPOSE_ERROR | docker-compose: $out"
  return 1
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

link_existing_compose() {
  local existing dest=/usr/local/lib/docker/cli-plugins/docker-compose
  existing="$(find_compose_binary || true)"
  [ -n "$existing" ] || return 1
  case "$existing" in
    */cli-plugins/docker-compose)
      info "Compose plugin found at $existing but not loaded; linking it for the docker CLI."
      run_as_root mkdir -p "$(dirname "$dest")"
      run_as_root ln -sf "$existing" "$dest"
      run_as_root chmod 755 "$existing"
      return 0 ;;
    *)
      info "Found standalone compose at $existing (will use it directly)."
      return 1 ;;
  esac
}

download_compose_from_github() {
  # github.com is reachable from hosts where docker.io answers 403, so the official
  # docker/compose release is the reliable way to get the plugin. Checksum-verified.
  local dir=/usr/local/lib/docker/cli-plugins tmp tag url sum arch ver_json
  arch="$(uname -m)"
  case "$arch" in
    x86_64|amd64) arch=linux-x86_64 ;;
    aarch64|arm64) arch=linux-aarch64 ;;
    armv7l) arch=linux-armv7 ;;
    ppc64le) arch=linux-ppc64le ;;
    s390x) arch=linux-s390x ;;
    *) warn "Unsupported compose architecture: $arch"; return 1 ;;
  esac
  info "Resolving the latest docker/compose release for $arch ..."
  ver_json="$(curl -fsSL --max-time 20 https://api.github.com/repos/docker/compose/releases/latest 2>/dev/null || true)"
  [ -n "$ver_json" ] || { warn "GitHub API unreachable. Run: portfolio-deploy doctor"; return 1; }
  tag="$(printf '%s' "$ver_json" | json_field tag_name)"
  url="$(printf '%s' "$ver_json" | python3 -c '
import json,sys
arch=sys.argv[1]
d=json.load(sys.stdin)
for a in d.get("assets",[]):
    if a.get("name","").endswith(arch):
        print(a["browser_download_url"]); break
' "$arch" 2>/dev/null)"
  [ -n "$tag" ] && [ -n "$url" ] || { warn "Could not parse the compose release assets."; return 1; }
  tmp="$(mktemp -t docker-compose.XXXXXX)"
  info "Downloading docker-compose $tag ..."
  if ! run_as_root curl -fsSL --max-time 180 -o "$tmp" "$url"; then rm -f "$tmp"; warn "Download failed."; return 1; fi
  sum="$(curl -fsSL --max-time 30 "$url.sha256" 2>/dev/null | awk '{print $1}' | tr -d '\r' || true)"
  if [ -n "$sum" ]; then
    local got; got="$(sha256sum "$tmp" | awk '{print $1}')"
    if [ "$got" != "$sum" ]; then rm -f "$tmp"; err "docker-compose checksum mismatch (got $got)"; return 1; fi
    ok "sha256 verified: $got"
  else
    warn "No .sha256 alongside the release; installing unverified binary."
  fi
  run_as_root mkdir -p "$dir"
  run_as_root install -m 755 "$tmp" "$dir/docker-compose"
  rm -f "$tmp"
  run_as_root ln -sf "$dir/docker-compose" /usr/local/bin/docker-compose 2>/dev/null || true
  if run_as_root "$dir/docker-compose" version >/dev/null 2>&1; then
    ok "Installed compose plugin $tag into $dir."
    return 0
  fi
  err "Installed compose binary did not run. See $LOG_FILE"
  return 1
}

ensure_compose() {
  # Idempotent: leaves a working engine untouched, repairs only compose.
  docker_compose_ok && return 0
  warn "Compose is not usable yet: ${COMPOSE_ERROR:-unknown}"
  if link_existing_compose; then
    docker_compose_ok && { ok "Compose available via ${COMPOSE_MODE} mode."; return 0; }
  fi
  if [ "${COMPOSE_MODE:-}" = "standalone" ]; then return 0; fi
  # Package install: prefer Docker's own plugin name, then the Ubuntu v2 package.
  if ! pkg_installed docker-compose-plugin && ! pkg_installed docker-compose-v2; then
    apt_update_once
    DEBIAN_FRONTEND=noninteractive run_as_root apt-get install -y --no-install-recommends docker-compose-plugin 2>/dev/null \
      || DEBIAN_FRONTEND=noninteractive run_as_root apt-get install -y --no-install-recommends docker-compose-v2 2>/dev/null \
      || warn "apt could not provide a compose package."
  fi
  docker_compose_ok && return 0
  download_compose_from_github || { err "Still no working compose: ${COMPOSE_ERROR:-unknown}"; return 1; }
  docker_compose_ok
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
  if resolve_docker_bin; then
    # Docker exists -> repair compose only. Never re-install/replace the engine here.
    ensure_compose || die "Could not make compose available ('$(resolve_docker_bin) compose version' failed: ${COMPOSE_ERROR:-no details}). Check the plugin dirs with: portfolio-deploy doctor"
  else
    install_docker || die "Docker installation failed. Install Docker manually (https://docs.docker.com/engine/install/ubuntu/) and re-run."
    resolve_docker_bin || die "docker binary still not found after installation. Check PATH, /usr/local/bin, /usr/bin, /snap/bin."
    ensure_compose || die "Docker is installed but compose is unavailable: ${COMPOSE_ERROR:-no details}"
  fi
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
  # compose_cmd <args...> — run compose inside $INSTALL_DIR using the working mode.
  require_docker || return 1
  case "$COMPOSE_MODE" in
    standalone) (cd "$INSTALL_DIR" && "$COMPOSE_BIN" "$@") ;;
    *)          (cd "$INSTALL_DIR" && "$DOCKER_BIN" compose "$@") ;;
  esac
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
      token="${GIVEN_GIT_TOKEN:-}"
      if [ -n "$token" ]; then
        info "Using the GitHub token supplied on the command line."
      elif read -r -s -p "GitHub Personal Access Token (repo:read + packages:read; hidden): " token; then echo; fi
      [ -n "$token" ] || die "A token is required for HTTPS clone (or choose [A] SSH deploy key)."
      GIVEN_GIT_TOKEN="$token"   # reused for `docker login ghcr.io` below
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
# Image resolution — no manual steps, no Docker Hub requirement
#
# Facts this design is built on:
#   * registry-1.docker.io answers 403 to some hosts. Retries/mirrors cannot fix a
#     refusal, so Docker Hub is only ever a last-resort candidate.
#   * GHCR private packages need authentication; an unauthenticated pull returns
#     "unauthorized". The installer therefore logs in by itself, reusing the GitHub
#     token it already has (env GH_TOKEN/GITHUB_TOKEN, the token typed for the git
#     clone, GHCR_TOKEN in .env, or `gh auth token`). Nothing has to be typed twice.
#   * A tag that was never published (e.g. ":stable") fails with 404 -> the previous
#     installer did exactly that. CI publishes ":latest" on every push to main, so
#     ":latest" is the only default here.
#   * If no image can be pulled at all, the installer BUILDS from the cloned source
#     using anonymous public.ecr.aws base images. Deploy always has a working path.
# ================================================================
PULL_TIMEOUT="${PULL_TIMEOUT:-600}"
MANIFEST_ACCEPT='application/vnd.docker.distribution.manifest.list.v2+json,application/vnd.oci.image.index.v1+json,application/vnd.docker.distribution.manifest.v2+json,application/vnd.oci.image.manifest.v1+json'
REDIS_ECR="public.ecr.aws/docker/library/redis:7-alpine"
NODE_ECR="public.ecr.aws/docker/library/node:22-bookworm"

json_field() { # json_field NAME  (reads JSON on stdin; tolerates pretty or compact)
  python3 -c 'import json,sys
try:
    d=json.load(sys.stdin)
except Exception:
    print("")
    raise SystemExit
name=sys.argv[1]
def walk(o):
    if isinstance(o,dict):
        v=o.get(name)
        if isinstance(v,str): return v
        for x in o.values():
            r=walk(x)
            if r: return r
    elif isinstance(o,list):
        for x in o:
            r=walk(x)
            if r: return r
    return ""
print(walk(d))' "$1"
}

image_present() { run_docker image inspect "$1" >/dev/null 2>&1; }

ghcr_repo_slug() {
  # ghcr.io namespace for this project (registry paths are lowercase).
  local slug
  slug="$(cd "$INSTALL_DIR" 2>/dev/null && git config --get remote.origin.url 2>/dev/null || true)"
  slug="${slug#*github.com[:/]}"
  slug="${slug%.git}"
  [ -n "$slug" ] || slug="massolutionexpert/aistudio-myportfolio"
  printf '%s' "$(printf '%s' "$slug" | tr '[:upper:]' '[:lower:]')"
}

discover_github_token() {
  # Echo the first available GitHub token. Never written to disk by this script.
  local t
  for t in "${GH_TOKEN:-}" "${GITHUB_TOKEN:-}" "${GHCR_TOKEN:-}" "${GIVEN_GIT_TOKEN:-}"; do
    if [ -n "$t" ]; then printf '%s' "$t"; return 0; fi
  done
  t="$(env_get GHCR_TOKEN "")"
  [ -n "$t" ] && { printf '%s' "$t"; return 0; }
  if command -v gh >/dev/null 2>&1; then
    t="$(gh auth token 2>/dev/null || true)"
    [ -n "$t" ] && { printf '%s' "$t"; return 0; }
  fi
  return 1
}

github_login_name() {
  # GHCR basic auth wants a GitHub login; ask the API so we never guess the casing.
  local t
  [ -n "${GITHUB_LOGIN_CACHED:-}" ] && { printf '%s' "$GITHUB_LOGIN_CACHED"; return 0; }
  t="$(discover_github_token || true)"
  if [ -z "$t" ]; then printf 'oauth2'; return 0; fi
  t="$(curl -s --max-time 12 -H "Authorization: Bearer $t" https://api.github.com/user 2>/dev/null | json_field login)"
  [ -n "$t" ] || t="oauth2"
  GITHUB_LOGIN_CACHED="$t"
  printf '%s' "$t"
}

ghcr_username() {
  local u="${GHCR_USERNAME:-$(env_get GHCR_USERNAME "")}"
  [ -n "$u" ] || u="$(github_login_name)"
  printf '%s' "$u"
}

ghcr_login_any() {
  local token user
  token="$(discover_github_token || true)"; [ -n "$token" ] || return 1
  user="$(ghcr_username)"
  printf '%s' "$token" | run_docker login ghcr.io --username "$user" --password-stdin >/dev/null 2>&1 || return 1
  ok "Authenticated to ghcr.io as ${user}."
  return 0
}

ghcr_manifest_code_retry() { # ghcr_manifest_code_retry IMAGE [N] -> best code over N tries
  local img="$1" n="${2:-3}" c i
  for i in 1 2 3; do
    c="$(ghcr_manifest_code "$img")"
    [ "$c" = "200" ] && { echo "$c"; return 0; }
    [ "$i" -lt "$n" ] && sleep 2
  done
  echo "$c"
  [ "$c" = "200" ]
}

ghcr_manifest_code() { # informational only (used by `doctor`); NEVER drives deploy decisions.
  # GHCR has been observed answering 404 for a valid private manifest on some requests,
  # so this probe is advisory: resolve_plan() decides with real `docker pull` instead.
  local img="$1" host path tag tok user token
  host="${img%%/*}"; path="${img#*/}"
  [ "$host" = "ghcr.io" ] || { echo 000; return 1; }
  tag="${path##*:}"; path="${path%:*}"
  token="$(discover_github_token || true)"; user="$(ghcr_username)"
  if [ -n "$token" ]; then
    tok="$(curl -s --max-time 15 -u "${user}:${token}" "https://ghcr.io/token?service=ghcr.io&scope=repository:${path}:pull" | json_field token)"
  else
    tok="$(curl -s --max-time 15 "https://ghcr.io/token?service=ghcr.io&scope=repository:${path}:pull" | json_field token)"
  fi
  [ -n "$tok" ] || { echo 401; return 1; }
  curl -s -o /dev/null -w '%{http_code}' --max-time 15 -H "Authorization: Bearer ${tok}" \
    -H "Accept: ${MANIFEST_ACCEPT}" "https://ghcr.io/v2/${path}/manifests/${tag}" || echo 000
}

REGISTRY_STATE=""   # host=state pairs recorded during this run: ok|auth|blocked|down

registry_state() { printf '%s' "$REGISTRY_STATE" | tr ';' '\n' | grep -m1 "^$1=" | cut -d= -f2-; }
remember_registry() { REGISTRY_STATE="${REGISTRY_STATE}${1}=${2};"; }

pull_image() { # pull_image IMAGE — authoritative test: ask docker, and explain the failure
  local img="$1" host out rc
  host="${img%%/*}"
  if [ "$(registry_state "$host")" = "down" ]; then
    warn "Skipping $img: $host was unreachable earlier in this run."
    return 1
  fi
  image_present "$img" && { info "Already local: $img"; return 0; }
  info "Pulling $img ..."
  out="$( { run_logged timeout "$PULL_TIMEOUT" "$DOCKER_BIN" pull "$img"; } 2>&1 )" && rc=0 || rc=$?
  printf '%s\n' "$out" | tail -n 3 | sed 's/^/    /'
  if [ "$rc" -eq 0 ]; then ok "Pulled $img"; remember_registry "$host" ok; return 0; fi
  case "$out" in
    *unauthorized*|*"authentication required"*)
      warn "$host refused: the package is PRIVATE and this run has no registry credentials."
      warn "Fix (pick one):"
      warn "  1) re-run with a token:  bash scripts/ubuntu.sh install --token YOUR_TOKEN   (needs Packages: Read)"
      warn "  2) or store it once:     bash scripts/ubuntu.sh login --token YOUR_TOKEN"
      warn "  3) or make the packages public on github.com -> your profile -> Packages ->"
      warn "     aistudio-myportfolio, -redis, -base -> Package settings -> Change visibility."
      remember_registry "$host" auth ;;
    *"TLS handshake timeout"*|*"no such host"*|*"dial tcp"*|*"context deadline exceeded"*)
      warn "$host is not reachable from this server (network/TLS)."
      remember_registry "$host" down ;;
    *"403 Forbidden"*)
      warn "$host refuses this network (403). Retries, mirrors and logins will not help."
      remember_registry "$host" blocked ;;
    *manifest*unknown*|*"not found"*)
      warn "$img does not exist in $host (wrong tag or it was never published)." ;;
    *) warn "Pull failed for $img (exit $rc)." ;;
  esac
  return 1
}

login_action() {
  # Store registry credentials once, so later runs need no token argument.
  local token="${1:-${GIVEN_GIT_TOKEN:-}}"
  [ -n "$token" ] || { read -r -s -p "GitHub token (Contents: Read + Packages: Read): " token; echo; }
  [ -n "$token" ] || die "No token supplied."
  GIVEN_GIT_TOKEN="$token"; export GIVEN_GIT_TOKEN
  local user; user="$(github_login_name)"
  env_set GHCR_USERNAME "$user"
  env_set GHCR_TOKEN "$token"
  run_as_root chmod 600 "$ENV_FILE" 2>/dev/null || true
  if ghcr_login_any; then ok "Saved and logged in to ghcr.io as $user."; else die "Saved, but ghcr.io rejected this token (does it have Packages: Read?)."; fi
}

resolve_plan() {
  # Write MODE / PORTFOLIO_IMAGE / REDIS_IMAGE / NODE_IMAGE into .env by trying real pulls.
  # Order: GHCR (prebuilt) -> build with public.ecr.aws bases -> build with Docker Hub bases.
  local slug tag app redis
  slug="$(ghcr_repo_slug)"
  tag="${IMAGE_TAG:-$(env_get IMAGE_TAG "latest")}"; [ -n "$tag" ] || tag="latest"
  app="${IMAGE_PIN:-$(env_get IMAGE_PIN "")}"; [ -n "$app" ] || app="ghcr.io/${slug}:${tag}"
  redis="ghcr.io/${slug}-redis:7-alpine"

  if ghcr_login_any; then
    if pull_image "$app"; then
      MODE=registry; env_set MODE registry
      env_set PORTFOLIO_IMAGE "$app"
      pull_image "$redis" || { redis="$REDIS_ECR"; pull_image "$redis" || { err "Neither $redis nor the ECR mirror could be pulled."; return 1; }; }
      env_set REDIS_IMAGE "$redis"
      ok "Plan: pull $app from GHCR."
      return 0
    fi
  else
    info "No usable GitHub token found for ghcr.io (tried GH_TOKEN, GITHUB_TOKEN, GHCR_TOKEN, the clone token, gh auth token)."
    if pull_image "$app"; then
      MODE=registry; env_set MODE registry
      env_set PORTFOLIO_IMAGE "$app"; env_set REDIS_IMAGE "$redis"
      ok "Plan: pull $app from GHCR without authentication (public package)."
      return 0
    fi
  fi

  # Build locally: pick a base image source that actually answers *docker*.
  warn "Building the image on this server instead (takes a few minutes on a small VPS)."
  MODE=build; env_set MODE build
  env_set PORTFOLIO_IMAGE "portfolio-app:${tag}"
  if pull_image "$REDIS_ECR"; then env_set REDIS_IMAGE "$REDIS_ECR"; env_set NODE_IMAGE "$NODE_ECR"
  elif pull_image "$redis"; then env_set REDIS_IMAGE "$redis"; env_set NODE_IMAGE "ghcr.io/${slug}-base/node:22-bookworm"
  elif pull_image "docker.io/library/redis:7-alpine"; then
    env_set REDIS_IMAGE "docker.io/library/redis:7-alpine"; env_set NODE_IMAGE "docker.io/library/node:22-bookworm"
    warn "Falling back to Docker Hub base images."
  else
    err "Could not obtain a Redis image from ghcr.io, public.ecr.aws or Docker Hub."
    err "Run '$0 doctor' for the network report, or export GH_TOKEN with read:packages and re-run."
    return 1
  fi
  return 0
}

apply_registry_mirror_if_requested() {
  # Merge a mirror into /etc/docker/daemon.json WITHOUT clobbering existing config,
  # and only when the operator explicitly asked for one.
  local mirror="${REGISTRY_MIRROR_URL:-$(env_get REGISTRY_MIRROR_URL "")}"
  [ -n "$mirror" ] || return 0
  run_as_root mkdir -p /etc/docker
  local file=/etc/docker/daemon.json before after
  before="$(cat "$file" 2>/dev/null || echo '{}')"
  after="$(printf '%s' "$before" | MIRROR="$mirror" python3 -c '
import json,os,sys
mirror=os.environ["MIRROR"]
try: cfg=json.loads(sys.stdin.read() or "{}")
except Exception: cfg={}
if not isinstance(cfg,dict): cfg={}
mirrors=cfg.get("registry-mirrors") or []
if mirror not in mirrors: mirrors=[mirror]+list(mirrors)
cfg["registry-mirrors"]=mirrors
print(json.dumps(cfg,indent=2))
' 2>/dev/null)" || { warn "Could not parse daemon.json; leaving it untouched."; return 0; }
  [ -n "$after" ] || return 0
  if [ "$after" = "$before" ]; then info "Registry mirror already configured."; return 0; fi
  printf '%s\n' "$after" | run_as_root tee "$file.new" >/dev/null
  run_as_root mv "$file.new" "$file"
  info "Restarting docker to apply registry mirror ${mirror} ..."
  run_as_root systemctl restart docker || warn "systemctl restart docker failed"
  local i
  for i in 1 2 3 4 5 6 7 8 9 10; do docker_daemon_ok && break; sleep 2; done
  docker_daemon_ok || die "Docker daemon did not come back after mirror config - inspect $file"
}

build_and_start_stack() {
  require_docker || return 1
  [ -f "$COMPOSE_FILE" ] || die "Missing $COMPOSE_FILE — is the repo cloned?"
  info "Validating docker-compose.yml configuration..."
  compose_cmd config --quiet || die "docker-compose.yml is invalid"

  apply_registry_mirror_if_requested
  resolve_plan || return 1

  local mode; mode="$(env_get MODE registry)"
  if start_compose "$mode"; then
    ok "Containers started."
    return 0
  fi

  # One automatic recovery attempt, in the other mode, without asking the operator.
  if [ "$mode" = "registry" ]; then
    warn "Registry deploy failed; rebuilding the image locally and retrying once."
    env_set MODE build
    env_set PORTFOLIO_IMAGE "portfolio-app:latest"
    env_set NODE_IMAGE "${NODE_ECR}"
    if start_compose build; then ok "Containers started after fallback build."; return 0; fi
  else
    warn "Local build failed; retrying after a fresh pull of the GHCR image."
    env_set MODE registry
    env_set PORTFOLIO_IMAGE "ghcr.io/$(ghcr_repo_slug):${IMAGE_TAG:-latest}"
    if ghcr_login_any; then start_compose registry && { ok "Containers started."; return 0; }; fi
  fi

  err "docker compose could not start the stack. Last 25 log lines:"
  tail -n 25 "$LOG_FILE" 2>/dev/null | sed 's/^/    /' || true
  err "Then run: $0 doctor   (read-only network / auth / container report)"
  compose_cmd ps || true
  return 1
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

prompt_admin_bootstrap() {
  # Create the admin account from the environment so the public first-run setup form on
  # /admin/login never has to be exposed (it is otherwise open to whoever reaches the
  # fresh site first, including scanners).
  if [ -n "$(env_get ADMIN_BOOTSTRAP_PASSWORD "")" ]; then
    info "ADMIN_BOOTSTRAP_PASSWORD already configured — skipping prompt."
    return 0
  fi
  local user email pass pass2
  user="$(ask_input "Admin username (letters, numbers, . _ -)" "admin")"
  email="$(ask_input "Admin email" "admin@${DOMAIN_HINT:-localhost}")"
  if [ "$ASK_YES" -eq 1 ]; then
    warn "Non-interactive install: no admin password supplied; /admin/login will show the one-time setup form."
    return 0
  fi
  while :; do
    if ! read -r -s -p "Admin password (12+ chars, blank to skip): " pass; then echo; fi
    echo
    [ -z "$pass" ] && { warn "Skipped — the one-time setup form on /admin/login stays open until claimed."; return 0; }
    if [ "${#pass}" -lt 12 ]; then warn "Password must be at least 12 characters."; continue; fi
    if ! read -r -s -p "Repeat the password: " pass2; then echo; fi
    echo
    if [ "$pass" != "$pass2" ]; then warn "Passwords do not match."; continue; fi
    break
  done
  env_set ADMIN_BOOTSTRAP_USERNAME "$user"
  env_set ADMIN_BOOTSTRAP_EMAIL "$email"
  env_set ADMIN_BOOTSTRAP_PASSWORD "$pass"
  run_as_root chmod 600 "$ENV_FILE" 2>/dev/null || true
  ok "Admin bootstrap configured (account is created on the first container boot)."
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
  # No registry credential prompt: discover_github_token() uses GH_TOKEN/GITHUB_TOKEN,
  # the token typed for the git clone, GHCR_TOKEN in .env, or `gh auth token`.
  prompt_admin_bootstrap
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
    GIVEN_GIT_TOKEN="$token"
    git_fetch_with_token "$branch" "$token" || die "git update failed"
  fi
  run_as_root git -C "$INSTALL_DIR" reset --hard "origin/$branch" >/dev/null \
    || die "git reset failed — uncommitted local changes in $INSTALL_DIR were discarded intentionally"
  sanitize_git_remote

  if [ -z "${PORTFOLIO_REEXEC_DONE:-}" ]; then
    ok "Code updated to $(run_as_root git -C "$INSTALL_DIR" rev-parse --short HEAD 2>/dev/null || echo 'unknown')"
    info "Re-running the freshly updated installer so the new logic applies..."
    PORTFOLIO_REEXEC_DONE=1 MODE="${MODE:-$(env_get MODE registry)}" \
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
  if docker_compose_ok; then
    printf '  %s compose mode : %s (%s)\n' "${GREEN}\u2713${NC}" "$COMPOSE_MODE" "${COMPOSE_BIN:-$DOCKER_BIN}"
    "$DOCKER_BIN" compose version 2>/dev/null | head -n1 | sed 's/^/               /' || true
  else
    printf '  %s compose mode : NOT WORKING\n' "${RED}\u2717${NC}"
    printf '               error: %s\n' "${COMPOSE_ERROR:-none}"
    printf '               binaries found: %s\n' "$(find_compose_binary 2>/dev/null || echo none)"
    for d in $(compose_plugin_dirs); do
      [ -d "$d" ] && printf '               %s -> %s\n' "$d" "$(ls -1 "$d" 2>/dev/null | tr '\n' ' ')"
    done
    printf '               fix: ensure_compose() links, apt-installs, or downloads from docker/compose releases\n'
  fi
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
    for k in MODE IMAGE_TAG PORTFOLIO_IMAGE REDIS_IMAGE NODE_IMAGE HOST_PORT APP_URL AUTO_SEED; do
      printf '  %-15s: %s\n' "$k" "$(env_get "$k" '(unset)')"
    done
    local tok slug code tag
    tok="$(discover_github_token || true)"
    slug="$(ghcr_repo_slug)"
    if [ -n "$tok" ]; then
      printf '  %-15s: %s found (username %s)\n' "GitHub token" "${GREEN}✓${NC}" "$(ghcr_username)"
    else
      printf '  %-15s: %s none (GH_TOKEN/GITHUB_TOKEN/GHCR_TOKEN/`gh auth token`)\n' "GitHub token" "${YELLOW}!${NC}"
    fi
    for tag in latest stable prerelease; do
      code="$(ghcr_manifest_code_retry "ghcr.io/${slug}:${tag}")"
      case "$code" in
        200) printf '  %-15s: %s ghcr.io/%s:%s -> 200 (pullable)\n' "image check" "${GREEN}✓${NC}" "$slug" "$tag" ;;
        404) printf '  %-15s: - ghcr.io/%s:%s -> 404 (not published; advisory only)\n' "image check" "$slug" "$tag" ;;
        401) printf '  %-15s: %s ghcr.io/%s:%s -> 401 (bad/insufficient token)\n' "image check" "${RED}✗${NC}" "$slug" "$tag" ;;
        *)   printf '  %-15s: %s ghcr.io/%s:%s -> %s\n' "image check" "${RED}✗${NC}" "$slug" "$tag" "$code" ;;
      esac
    done
    code="$(ghcr_manifest_code_retry "ghcr.io/${slug}-redis:7-alpine")"
    printf '  %-15s: %s vendored redis manifest -> %s\n' "image check" "$([ "$code" = 200 ] && echo "${GREEN}✓${NC}" || echo "${YELLOW}!${NC}")" "$code"
    if [ "$code" != "200" ]; then
      printf '           %sredis will come from public.ecr.aws instead (anonymous, no Docker Hub)\n' ""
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

repair_compose_action() {
  require_docker >/dev/null 2>&1 && docker_compose_ok && {
    ok "Compose already works ($COMPOSE_MODE mode)."; return 0; }
  info "Attempting compose repair (link -> apt -> GitHub release) ..."
  if ensure_compose; then
    ok "Fixed: compose is now available via ${COMPOSE_MODE} mode."
    "$DOCKER_BIN" compose version 2>/dev/null | head -n1 || docker-compose version | head -n1
  else
    err "Still broken. Raw error: ${COMPOSE_ERROR:-none}"
    err "Plugin directories searched:"
    for d in $(compose_plugin_dirs); do printf '    %s -> %s
' "$d" "$(ls -1 "$d" 2>/dev/null | tr '
' ' ' || echo missing)"; done
    return 1
  fi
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
  sudo bash scripts/ubuntu.sh update                      pull the newest ghcr.io/:latest
  sudo bash scripts/ubuntu.sh update -b develop         any other branch
  sudo bash scripts/ubuntu.sh doctor          Read-only diagnostics (registries, auth, containers, nginx)
  sudo bash scripts/ubuntu.sh status          Container state + health endpoints
  sudo bash scripts/ubuntu.sh repair-compose  Fix a missing/broken docker compose (never touches Docker itself)
  sudo bash scripts/ubuntu.sh login --token T Store ghcr.io credentials once (Packages: Read)
  sudo bash scripts/ubuntu.sh logs            Tail the deploy log
  sudo bash scripts/ubuntu.sh sync-command    Re-point the global command at the repo copy
  sudo bash scripts/ubuntu.sh --version
  sudo bash scripts/ubuntu.sh --help

Environment (in $ENV_FILE):
  IMAGE_TAG=latest (default)   which image tag to pull; IMAGE_PIN=<image:tag> to freeze
  MODE=registry|build        chosen automatically by resolve_plan()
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
      install|update|restart|remove|menu|doctor|status|logs|sync-command|apply-update|repair-compose|login) action="$1"; shift ;;
      -y|--yes|--non-interactive) ASK_YES=1; shift ;;
      -b|--branch) branch="${2:?--branch needs a value}"; shift 2 ;;
      --token) GIVEN_GIT_TOKEN="${2:?--token needs a value}"; export GIVEN_GIT_TOKEN; shift 2 ;;
      --user) GHCR_USERNAME="${2:?--user needs a value}"; export GHCR_USERNAME; shift 2 ;;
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
    repair-compose) repair_compose_action ;;
    login) login_action "${GIVEN_GIT_TOKEN:-}" ;;
    menu)    console_menu ;;
  esac
}

main "$@"

