#!/usr/bin/env bash
set -Eeuo pipefail

log(){ printf '[portfolio] %s\n' "$*"; }
die(){ printf '[portfolio] ERROR: %s\n' "$*" >&2; exit 1; }

if [ "${1:-}" = "--selftest" ]; then
  bash -n "$0"
  log "Prerequisites helper selftest: passed"
  exit 0
fi

if [ "${1:-}" = "--check" ]; then
  for tool in curl jq openssl docker systemctl sqlite3 tar sha256sum; do
    command -v "$tool" >/dev/null 2>&1 || die "Missing prerequisite: $tool"
  done
  docker compose version >/dev/null 2>&1 || die "Docker Compose v2 is missing."
  docker info >/dev/null 2>&1 || die "Docker daemon is not ready."
  log "All required server prerequisites are available."
  exit 0
fi

[ "$(id -u)" -eq 0 ] || die "Run prerequisite setup as root."
command -v apt-get >/dev/null 2>&1 || die "Only Ubuntu/Debian systems using apt are supported."
. /etc/os-release
case "${ID:-}" in ubuntu|debian) ;; *) die "Unsupported distribution: ${ID:-unknown}. Supported: Ubuntu and Debian.";; esac
[ -n "${VERSION_CODENAME:-}" ] || die "Could not determine distribution codename."
ARCH="$(dpkg --print-architecture)"
case "$ARCH" in amd64|arm64) ;; *) die "Unsupported CPU architecture: $ARCH";; esac

export DEBIAN_FRONTEND=noninteractive
log "Installing required host utilities..."
apt-get update
apt-get install -y ca-certificates curl jq openssl sudo sqlite3 tar gzip coreutils

ensure_docker_repository(){
  install -m 0755 -d /etc/apt/keyrings
  curl --retry 3 --retry-delay 2 --connect-timeout 10 -fsSL "https://download.docker.com/linux/${ID}/gpg" -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  printf 'deb [arch=%s signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/%s %s stable\n' "$ARCH" "$ID" "$VERSION_CODENAME" > /etc/apt/sources.list.d/docker.list
  apt-get update
}

if ! command -v docker >/dev/null 2>&1 || ! docker compose version >/dev/null 2>&1; then
  log "Installing Docker Engine and Compose v2 from the official Docker repository..."
  ensure_docker_repository
  apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
else
  log "Docker Engine and Compose v2 are already installed."
fi

command -v systemctl >/dev/null 2>&1 || die "systemd is required."
systemctl enable --now docker
log "Waiting for Docker daemon..."
ready=0
for _ in $(seq 1 30); do
  if docker info >/dev/null 2>&1; then ready=1; break; fi
  sleep 2
done
[ "$ready" -eq 1 ] || die "Docker daemon did not become ready. Check: systemctl status docker"
docker compose version >/dev/null 2>&1 || die "Docker Compose v2 is unavailable."
sqlite3 --version >/dev/null
log "Prerequisites ready: $(docker --version); $(docker compose version | head -n 1); $(sqlite3 --version | awk '{print $1}')"
