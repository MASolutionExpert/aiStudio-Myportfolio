#!/usr/bin/env bash
# Portfolio server prerequisites.
#
# Installs everything the deployment needs, from the distribution packages:
#   * the download and checksum tools (curl, jq, coreutils)
#   * the database tooling (sqlite3)
#   * Docker Engine with the Compose v2 plugin
#   * the web server and the certificate tooling (nginx, certbot)
#
# An existing Docker Engine is never replaced: only the missing pieces are added.
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$SCRIPT_DIR/apt-safe.sh"

log(){ printf '[portfolio] %s\n' "$*"; }
step(){ printf '[portfolio] ==> %s\n' "$*"; }
die(){ printf '[portfolio] ERROR: %s\n' "$*" >&2; exit 1; }

if [ "${1:-}" = "--selftest" ]; then
  bash -n "$0"
  bash "$SCRIPT_DIR/apt-safe.sh" --selftest
  missing=0
  for tool in curl jq openssl tar sha256sum; do
    command -v "$tool" >/dev/null 2>&1 || { log "Missing tool: $tool"; missing=1; }
  done
  # sqlite3 is only needed for the database round trip. The self test has to stay
  # usable on a workstation that never installs it.
  command -v sqlite3 >/dev/null 2>&1 || log "Note: sqlite3 is not installed - the database round trip is skipped in this self test."
  [ "$missing" -eq 0 ] || die "The prerequisite helper is missing a required tool."
  log "Prerequisites helper selftest: passed"
  exit 0
fi

CHECK_ONLY=0
[ "${1:-}" = "--check" ] && CHECK_ONLY=1

[ "$(id -u)" -eq 0 ] || die "Run the prerequisite setup as root."
command -v apt-get >/dev/null 2>&1 || die "Only Ubuntu and Debian systems using apt are supported."
. /etc/os-release
case "${ID:-}" in
  ubuntu|debian) ;;
  *) die "Unsupported distribution: ${ID:-unknown}. Supported: Ubuntu and Debian." ;;
esac
[ -n "${VERSION_CODENAME:-}" ] || die "Could not determine the distribution codename."
ARCH="$(dpkg --print-architecture)"
case "$ARCH" in
  amd64|arm64) ;;
  *) die "Unsupported CPU architecture: $ARCH." ;;
esac
command -v systemctl >/dev/null 2>&1 || die "systemd is required."
export DEBIAN_FRONTEND=noninteractive

# ---------------------------------------------------------------------------
# 1. base packages
# ---------------------------------------------------------------------------
BASE_PACKAGES="ca-certificates curl jq openssl sqlite3 tar gzip coreutils gnupg"
WEB_PACKAGES="nginx certbot python3-certbot-nginx"

check_base(){
  local tool
  for tool in curl jq openssl sqlite3 tar sha256sum; do
    command -v "$tool" >/dev/null 2>&1 || return 1
  done
  return 0
}

install_base(){
  step "Installing the base packages"
  portfolio_apt_update_without_docker || die "Could not refresh the Ubuntu/Debian package indexes (Docker's third-party source was excluded)."
  apt-get install -y $BASE_PACKAGES || die "Could not install the base packages."
}

if [ "$CHECK_ONLY" -eq 1 ]; then
  check_base || die "A required base tool is missing."
  docker --version >/dev/null 2>&1 || die "Docker Engine is missing."
  docker compose version >/dev/null 2>&1 || die "Docker Compose v2 is missing."
  docker info >/dev/null 2>&1 || die "The Docker daemon is not ready."
  log "All required server prerequisites are available."
  exit 0
fi

if ! check_base; then
  install_base
fi
for tool in curl jq openssl sqlite3 tar sha256sum; do
  command -v "$tool" >/dev/null 2>&1 || die "Required tool missing: $tool"
done
log "Base packages are ready."

# ---------------------------------------------------------------------------
# 2. Docker Engine + Compose v2
# ---------------------------------------------------------------------------
ensure_docker(){
  local docker_ready=0
  if command -v docker >/dev/null 2>&1; then
    if docker compose version >/dev/null 2>&1; then
      docker_ready=1
      log "Docker Engine and Compose v2 are already installed - keeping the current installation."
    else
      log "Docker Engine is present but the Compose v2 plugin is missing - adding only the plugin."
      portfolio_apt_update_without_docker || die "Could not refresh the package indexes to install Compose v2."
      if apt-cache policy docker-compose-v2 2>/dev/null | grep -qE 'Candidate: [^()]'; then
        apt-get install -y docker-compose-v2 || die "Could not install the Compose v2 plugin."
      else
        die "Docker Engine is installed but Compose v2 is unavailable. The existing Docker Engine was not replaced; install the Compose v2 plugin and rerun."
      fi
      docker compose version >/dev/null 2>&1 || die "The Compose v2 plugin is still not available."
      docker_ready=1
    fi
  fi

  if [ "$docker_ready" -eq 0 ]; then
    step "Installing Docker Engine and Compose v2"
    if curl --retry 2 --retry-delay 2 --connect-timeout 10 -fsSL "https://download.docker.com/linux/${ID}/gpg" -o /tmp/portfolio-docker.asc; then
      install -m 0755 -d /etc/apt/keyrings
      install -m 0644 /tmp/portfolio-docker.asc /etc/apt/keyrings/docker.asc
      rm -f /tmp/portfolio-docker.asc
      printf 'deb [arch=%s signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/%s %s stable\n' "$ARCH" "${ID}" "${VERSION_CODENAME}" > /etc/apt/sources.list.d/portfolio-docker.list
      if apt-get update && apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin; then
        docker_ready=1
      fi
    fi
    if [ "$docker_ready" -eq 0 ]; then
      log "The official Docker repository is unavailable - falling back to the distribution packages."
      rm -f /etc/apt/sources.list.d/portfolio-docker.list
      portfolio_apt_update_without_docker || die "Could not refresh the package indexes for the Docker fallback."
      if apt-cache show docker.io >/dev/null 2>&1 && apt-cache show docker-compose-v2 >/dev/null 2>&1; then
        apt-get install -y docker.io docker-compose-v2 || die "Could not install the Docker packages."
        docker_ready=1
      else
        die "Docker is not installed and neither the official repository nor the distribution packages are available. Restore access to download.docker.com or install Docker Engine + Compose v2, then rerun."
      fi
    fi
  fi

  systemctl enable --now docker >/dev/null 2>&1 || true
  local ready=0 i
  for i in $(seq 1 30); do
    if docker info >/dev/null 2>&1; then ready=1; break; fi
    sleep 2
  done
  [ "$ready" -eq 1 ] || die "The Docker daemon did not become ready. Check: systemctl status docker"
  docker compose version >/dev/null 2>&1 || die "Docker Compose v2 is unavailable."
  log "Docker is ready: $(docker --version)"
}

ensure_docker

# ---------------------------------------------------------------------------
# 3. web server + certificates
# ---------------------------------------------------------------------------
if ! command -v nginx >/dev/null 2>&1 || ! command -v certbot >/dev/null 2>&1; then
  step "Installing the web server and the certificate tooling"
  portfolio_apt_update_without_docker || die "Could not refresh the package indexes for the web server."
  apt-get install -y $WEB_PACKAGES || die "Could not install nginx and certbot."
fi
nginx -v 2>&1 | head -n1 || true
certbot --version 2>/dev/null || true

# ---------------------------------------------------------------------------
# 4. final verification
# ---------------------------------------------------------------------------
step "Verifying the installation"
for tool in curl jq openssl sqlite3 tar sha256sum; do
  command -v "$tool" >/dev/null 2>&1 || die "Required tool missing: $tool"
done
command -v sudo >/dev/null 2>&1 || log "sudo is not installed - only the root user can manage the portfolio on this host."
docker compose version >/dev/null 2>&1 || die "Docker Compose v2 is unavailable."
docker info >/dev/null 2>&1 || die "The Docker daemon is not ready."
log "All prerequisites are ready: $(docker --version), $(docker compose version | head -n 1), $(sqlite3 --version | awk '{print $1}')"
