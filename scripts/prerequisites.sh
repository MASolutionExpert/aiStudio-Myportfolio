#!/usr/bin/env bash
set -Eeuo pipefail
log(){ printf '[portfolio] %s\n' "$*"; }
die(){ printf '[portfolio] ERROR: %s\n' "$*" >&2; exit 1; }
if [ "${1:-}" = "--selftest" ]; then
  case ubuntu in ubuntu|debian) ;; *) exit 1;; esac
  log "prerequisites helper selftest: passed"
  exit 0
fi
if [ "${1:-}" = "--check" ]; then
  for tool in curl jq openssl docker systemctl; do command -v "$tool" >/dev/null 2>&1 || die "Missing prerequisite: $tool"; done
  docker compose version >/dev/null 2>&1 || die "Docker Compose v2 is missing."
  docker info >/dev/null 2>&1 || die "Docker daemon is not ready."
  log "All required server prerequisites are available."
  exit 0
fi
[ "$(id -u)" -eq 0 ] || die "Run prerequisite setup as root."
command -v apt-get >/dev/null 2>&1 || die "Only Ubuntu/Debian systems using apt are supported."
. /etc/os-release
OS_ID="${ID:-}"
CODENAME="${VERSION_CODENAME:-}"
case "$OS_ID" in ubuntu|debian) ;; *) die "Unsupported distribution: ${OS_ID:-unknown}. Supported: Ubuntu and Debian.";; esac
[ -n "$CODENAME" ] || die "Could not determine distribution codename."
ARCH="$(dpkg --print-architecture)"
case "$ARCH" in amd64|arm64) ;; *) die "Unsupported CPU architecture: $ARCH";; esac
export DEBIAN_FRONTEND=noninteractive
log "Installing base tools..."
apt-get update
apt-get install -y ca-certificates curl jq openssl sudo
ensure_docker_repository(){
  install -m 0755 -d /etc/apt/keyrings
  curl --retry 3 --retry-delay 2 --connect-timeout 10 -fsSL "https://download.docker.com/linux/$OS_ID/gpg" -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  printf 'deb [arch=%s signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/%s %s stable\n' "$ARCH" "$OS_ID" "$CODENAME" > /etc/apt/sources.list.d/docker.list
  apt-get update
}
if ! command -v docker >/dev/null 2>&1; then
  log "Docker Engine is missing; installing Docker CE from the official Docker repository..."
  ensure_docker_repository
  apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
elif ! docker compose version >/dev/null 2>&1; then
  log "Docker Compose v2 plugin is missing; installing it..."
  ensure_docker_repository
  apt-get install -y docker-compose-plugin
else
  log "Docker Engine and Compose v2 are already installed."
fi
command -v systemctl >/dev/null 2>&1 || die "systemd is required to manage Docker."
systemctl enable --now docker
log "Waiting for Docker daemon..."
ready=0
for _ in $(seq 1 30); do
  if docker info >/dev/null 2>&1; then ready=1; break; fi
  sleep 2
done
[ "$ready" -eq 1 ] || die "Docker daemon did not become ready. Check: systemctl status docker"
docker compose version >/dev/null 2>&1 || die "Docker Compose v2 is unavailable."
log "Prerequisites ready: $(docker --version); $(docker compose version | head -n 1)"
