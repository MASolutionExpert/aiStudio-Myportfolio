#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$SCRIPT_DIR/apt-safe.sh"
log(){ printf '[portfolio] %s\n' "$*"; }
die(){ printf '[portfolio] ERROR: %s\n' "$*" >&2; exit 1; }

if [ "${1:-}" = "--selftest" ]; then
  bash -n "$0"
  bash "$SCRIPT_DIR/apt-safe.sh" --selftest
  log "Prerequisites helper selftest: passed"
  exit 0
fi

if [ "${1:-}" = "--check" ]; then
  for tool in curl jq openssl docker systemctl sqlite3 tar sha256sum sudo; do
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
command -v systemctl >/dev/null 2>&1 || die "systemd is required."

export DEBIAN_FRONTEND=noninteractive
log "Checking host utilities..."
missing=()
for tool in curl jq openssl sqlite3 tar sha256sum sudo; do
  command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
done
if [ "${#missing[@]}" -gt 0 ]; then
  portfolio_apt_update_without_docker || die "Ubuntu/Debian package indexes could not be refreshed. Docker's third-party repository was excluded."
  apt-get install -y ca-certificates curl jq openssl sudo sqlite3 tar gzip coreutils
fi

docker_ready=0
if command -v docker >/dev/null 2>&1; then
  if docker compose version >/dev/null 2>&1; then
    docker_ready=1
    log "Docker Engine and Compose v2 are already installed; skipping Docker repository setup."
  else
    log "Docker Engine is present but Compose v2 is missing; preserving the existing Engine."
    portfolio_apt_update_without_docker || die "Could not refresh Ubuntu/Debian package indexes to install Compose v2."
    if apt-cache policy docker-compose-v2 2>/dev/null | grep -qE 'Candidate: [^()]'; then
      apt-get install -y docker-compose-v2
      docker compose version >/dev/null 2>&1 && docker_ready=1
    fi
    [ "$docker_ready" -eq 1 ] || die "Docker Engine is installed but Compose v2 is unavailable. The installer did not replace your existing Docker Engine. Install the Compose v2 plugin, then rerun."
  fi
fi

if [ "$docker_ready" -eq 0 ]; then
  log "Docker is missing. Trying the official Docker repository first..."
  if curl --retry 2 --retry-delay 2 --connect-timeout 10 -fsSL "https://download.docker.com/linux/${ID}/gpg" -o /tmp/portfolio-docker.asc; then
    install -m 0755 -d /etc/apt/keyrings
    install -m 0644 /tmp/portfolio-docker.asc /etc/apt/keyrings/docker.asc
    rm -f /tmp/portfolio-docker.asc
    printf 'deb [arch=%s signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/%s %s stable\\n' "$ARCH" "$ID" "$VERSION_CODENAME" > /etc/apt/sources.list.d/portfolio-docker.list
    if apt-get update && apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin; then
      docker_ready=1
    fi
  fi

  if [ "$docker_ready" -eq 0 ]; then
    log "Official Docker repository is unavailable. Falling back to distribution packages."
    rm -f /etc/apt/sources.list.d/portfolio-docker.list
    portfolio_apt_update_without_docker || die "Could not refresh Ubuntu/Debian package indexes for the Docker fallback."
    if apt-cache show docker.io >/dev/null 2>&1 && apt-cache show docker-compose-v2 >/dev/null 2>&1; then
      apt-get install -y docker.io docker-compose-v2
      docker_ready=1
    else
      die "Docker is not installed and neither the official Docker repository nor distribution packages are available. Restore network access to download.docker.com or install Docker Engine + Compose v2, then rerun this installer."
    fi
  fi
fi

systemctl enable --now docker
log "Waiting for Docker daemon..."
ready=0
for _ in $(seq 1 30); do
  if docker info >/dev/null 2>&1; then ready=1; break; fi
  sleep 2
done
[ "$ready" -eq 1 ] || die "Docker daemon did not become ready. Check: systemctl status docker"
docker compose version >/dev/null 2>&1 || die "Docker Compose v2 is unavailable."
for tool in curl jq openssl sqlite3 tar sha256sum sudo; do command -v "$tool" >/dev/null 2>&1 || die "Required host utility is missing: $tool"; done
log "Prerequisites ready: $(docker --version); $(docker compose version | head -n 1); $(sqlite3 --version | awk '{print $1}')"
