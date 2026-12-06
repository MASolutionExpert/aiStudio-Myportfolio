#!/usr/bin/env bash
# Portfolio installer - one command, no credentials required.
#
#   curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/install.sh | sudo bash
#
# It installs the host prerequisites, downloads the newest CI verified release
# bundle, checks every file against its SHA-256 manifest, installs the
# `portfolio` command and opens the interactive menu.
#
# The application image is obtained without any token: the installer pulls the
# immutable image that CI built, and when the container package is private it
# builds the released source tree on the server instead.
set -Eeuo pipefail

REPO="MASolutionExpert/aiStudio-Myportfolio"
API="https://api.github.com/repos/$REPO"
RAW="https://raw.githubusercontent.com/$REPO"
FEED="https://github.com/$REPO/releases.atom"
GITHUB_TOKEN="${GITHUB_TOKEN:-${GH_TOKEN:-}}"
INSTALL_DIR="${INSTALL_DIR:-/opt/portfolio}"
BIN_DIR="${BIN_DIR:-/usr/local/bin}"
MODE="auto"
CHANNEL="candidate"
REQUESTED=""
COMMAND="menu"
UNATTENDED=0
TOKEN_STDIN=0
DOMAIN="${PORTFOLIO_DOMAIN:-}"
CERT_EMAIL="${PORTFOLIO_CERT_EMAIL:-}"
PORT="${PORTFOLIO_PORT:-3000}"
ADMIN_USER="${PORTFOLIO_ADMIN_USER:-admin}"
ADMIN_EMAIL="${PORTFOLIO_ADMIN_EMAIL:-}"
ADMIN_PASSWORD="${PORTFOLIO_ADMIN_PASSWORD:-}"

ORIGINAL_ARGS=("$@")

FILES=(scripts/apt-safe.sh scripts/prerequisites.sh scripts/install.sh scripts/portfolio-tui.sh scripts/backup.sh scripts/restore-test.sh docker-compose.yml deploy/nginx/portfolio.conf.template)

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C_RESET=$'\033[0m'; C_DIM=$'\033[2m'; C_BOLD=$'\033[1m'
  C_RED=$'\033[31m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'; C_CYAN=$'\033[36m'
else
  C_RESET=""; C_DIM=""; C_BOLD=""; C_RED=""; C_GREEN=""; C_YELLOW=""; C_CYAN=""
fi

step(){ printf '\n%s==> %s%s\n' "$C_CYAN$C_BOLD" "$*" "$C_RESET"; }
info(){ printf '       %s%s%s\n' "$C_DIM" "$*" "$C_RESET"; }
ok(){ printf '  %sok%s   %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn(){ printf '  %swarn%s %s\n' "$C_YELLOW" "$C_RESET" "$*"; }
die(){ printf '\n%sERROR%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; exit 1; }

usage(){
  cat <<'HELP'
Portfolio installer - Ubuntu 22.04/24.04 and Debian 12/13, amd64 or arm64.

  curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/install.sh | sudo bash

What it does, in order:
  1. installs the host prerequisites (Docker + Compose v2, nginx, certbot, jq, sqlite3)
  2. downloads the newest CI verified release bundle and checks every file against
     its SHA-256 manifest
  3. installs the management scripts and the `portfolio` command
  4. opens the interactive menu

Options:
  --mode=auto|registry|source   how the application image is obtained
                                 auto     = pull the image CI built, build the
                                            release source locally when the
                                            container package is private
                                 registry = only pull the prebuilt image
                                 source   = always build the released source
  --channel=candidate|stable    which release line to install (default: candidate)
  --release=vX.Y.Z-rc.N        install one exact release
  --command=<menu|install|...>  what to run afterwards (default: menu)
  --no-menu                     install the prerequisites and stop
  --unattended                  never ask a question; read the PORTFOLIO_* variables
  --domain=NAME                 unattended: the public domain name
  --email=ADDRESS               unattended: the certificate contact email
  --port=PORT                   unattended: the application port (default 3000)
  --admin-user=NAME             unattended: the administrator username (default admin)
  --admin-password=SECRET       unattended: the administrator password
  --help                        show this help
HELP
}

for arg in "$@"; do
  case "$arg" in
    --mode=*) MODE="${arg#*=}" ;;
    --channel=*) CHANNEL="${arg#*=}" ;;
    --release=*) REQUESTED="${arg#*=}" ;;
    --command=*) COMMAND="${arg#*=}" ;;
    --domain=*) DOMAIN="${arg#*=}" ;;
    --email=*) CERT_EMAIL="${arg#*=}" ;;
    --port=*) PORT="${arg#*=}" ;;
    --admin-user=*) ADMIN_USER="${arg#*=}" ;;
    --admin-password=*) ADMIN_PASSWORD="${arg#*=}" ;;
    --no-menu) COMMAND="none" ;;
    --unattended) UNATTENDED=1 ;;
    --token-stdin) TOKEN_STDIN=1 ;;
    --help|-h) usage; exit 0 ;;
    *) die "Unknown option: $arg (run with --help)" ;;
  esac
done

case "$MODE" in
  auto|registry|source) ;;
  *) die "Unknown mode: $MODE (use auto, registry or source)" ;;
esac

if [ "$(id -u)" -ne 0 ]; then
  if [ -r "${BASH_SOURCE[0]:-}" ] && [ "${BASH_SOURCE[0]}" != "bash" ]; then
    info "Re-running with sudo..."
    exec sudo -- bash "${BASH_SOURCE[0]}" "${ORIGINAL_ARGS[@]}"
  fi
  die "This installer needs root. Run it as: curl -fsSL https://raw.githubusercontent.com/$REPO/main/install.sh | sudo bash"
fi

printf '%s' "$C_CYAN"
cat <<'BANNER'
 +-------------------------------------------------------------------------- +
 |  PORTFOLIO  ·  server installer                                           |
 +-------------------------------------------------------------------------- +
BANNER
printf '%s' "$C_RESET"
# ---------------------------------------------------------------------------
# The anonymous GitHub API is limited to 60 requests per hour and IP. A token
# lifts that limit and the release atom feed - which is not rate limited - is
# the fallback.
api_get(){
  local url="$1"
  if [ -n "$GITHUB_TOKEN" ]; then
    curl --retry 3 --connect-timeout 10 -fsSL -H "Authorization: Bearer $GITHUB_TOKEN" "$url"
  else
    curl --retry 3 --connect-timeout 10 -fsSL "$url"
  fi
}
feed_tags(){
  curl --retry 3 --connect-timeout 10 -fsSL "$FEED" 2>/dev/null | grep -o 'Repository/[0-9]*/v[^<]*' | sed 's|.*/||'
}
latest_stable_tag(){
  curl --retry 3 --connect-timeout 10 -fsSL -o /dev/null -w '%{url_effective}' "https://github.com/$REPO/releases/latest" 2>/dev/null | sed 's|.*/||'
}

# --------------------------------------------------------------------------
step "Preparing the download tools"
export DEBIAN_FRONTEND=noninteractive
missing=()
for tool in curl jq sha256sum tar; do command -v "$tool" >/dev/null 2>&1 || missing+=("$tool"); done
if [ "${#missing[@]}" -gt 0 ]; then
  apt-get update >/dev/null 2>&1 || true
  apt-get install -y ca-certificates curl jq coreutils tar >/dev/null 2>&1 || die "Could not install the download tools (${missing[*]})."
fi
for tool in curl jq sha256sum tar; do command -v "$tool" >/dev/null 2>&1 || die "Required tool missing: $tool"; done
ok "curl, jq, tar and sha256sum are ready"

# --------------------------------------------------------------------------
step "Finding the release to install"
if [ -n "$REQUESTED" ]; then
  TAG="$REQUESTED"
else
  RELEASES="$(api_get "$API/releases?per_page=100" || true)"
  if [ "$CHANNEL" = "stable" ]; then
    TAG="$(printf '%s' "$RELEASES" | jq -r '[.[] | select(.draft == false and .prerelease == false) | select(.tag_name | test("^v[0-9]+[.][0-9]+[.][0-9]+$"))] | sort_by(.published_at) | last | .tag_name // empty' 2>/dev/null || true)"
    [ -n "$TAG" ] || TAG="$(feed_tags | grep -E '^v[0-9]+[.][0-9]+[.][0-9]+$' | head -n1 || true)"
    [ -n "$TAG" ] || TAG="$(latest_stable_tag || true)"
  else
    TAG="$(printf '%s' "$RELEASES" | jq -r '[.[] | select(.draft == false and .prerelease == true) | select(.tag_name | test("^v[0-9]+[.][0-9]+[.][0-9]+-rc[.][0-9]+$")) | select(any(.assets[]?; .name == "portfolio-bundle.sha256"))] | sort_by(.published_at) | last | .tag_name // empty' 2>/dev/null || true)"
    [ -n "$TAG" ] || TAG="$(feed_tags | grep -E '^v[0-9]+[.][0-9]+[.][0-9]+-rc[.][0-9]+$' | head -n1 || true)"
  fi
  [ -n "$TAG" ] || die "No $CHANNEL release is available yet. Check the network or set GITHUB_TOKEN."
fi
ok "Release $TAG"

# --------------------------------------------------------------------------
step "Downloading and verifying the release bundle"
STAGE="$(mktemp -d /tmp/portfolio-bootstrap.XXXXXX)"
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/scripts" "$STAGE/deploy/nginx"
RELEASE="$(api_get "$API/releases/tags/$TAG" || true)"
MANIFEST_URL="$(printf '%s' "$RELEASE" | jq -r '.assets[]? | select(.name == "portfolio-bundle.sha256") | .browser_download_url' 2>/dev/null | head -n1 || true)"
# The asset URL of a published release is deterministic, so the manifest is still
# reachable when the API is rate limited.
[ -n "$MANIFEST_URL" ] || MANIFEST_URL="https://github.com/$REPO/releases/download/$TAG/portfolio-bundle.sha256"
curl --retry 3 --connect-timeout 10 -fsSL "$MANIFEST_URL" -o "$STAGE/portfolio-bundle.sha256" || die "Could not download the checksum manifest of $TAG."
for file in "${FILES[@]}"; do
  curl --retry 3 --connect-timeout 10 -fsSL "$RAW/$TAG/$file" -o "$STAGE/$file" || die "Could not download $file from $TAG."
  grep -Fq "  $file" "$STAGE/portfolio-bundle.sha256" || die "The checksum manifest does not include $file."
done
( cd "$STAGE" && sha256sum -c portfolio-bundle.sha256 >/dev/null ) || die "The checksum verification failed. Nothing was installed."
ok "all ${#FILES[@]} files match their SHA-256 manifest"

# --------------------------------------------------------------------------
step "Installing the server prerequisites"
bash "$STAGE/scripts/prerequisites.sh" || die "The server prerequisites could not be installed."

# --------------------------------------------------------------------------
step "Installing the management scripts"
install -d -m 0755 "$INSTALL_DIR/scripts" "$INSTALL_DIR/deploy/nginx"
for file in "${FILES[@]}"; do
  if [[ "$file" == scripts/*.sh ]]; then
    install -m 0755 "$STAGE/$file" "$INSTALL_DIR/$file.new" && mv -f "$INSTALL_DIR/$file.new" "$INSTALL_DIR/$file"
  else
    install -m 0644 "$STAGE/$file" "$INSTALL_DIR/$file.new" && mv -f "$INSTALL_DIR/$file.new" "$INSTALL_DIR/$file"
  fi
done
install -d -m 0755 "$BIN_DIR"
cat > "$BIN_DIR/portfolio.new" <<LAUNCHER
#!/usr/bin/env bash
set -euo pipefail
MANAGER="$INSTALL_DIR/scripts/install.sh"
[ -f "\$MANAGER" ] || { echo "The portfolio manager is not installed. Run the one-line installer first." >&2; exit 1; }
if [ "\$(id -u)" -eq 0 ]; then exec bash "\$MANAGER" "\$@"; fi
command -v sudo >/dev/null 2>&1 || { echo "sudo is required to manage the portfolio server." >&2; exit 1; }
exec sudo bash "\$MANAGER" "\$@"
LAUNCHER
chmod 0755 "$BIN_DIR/portfolio.new"
mv -f "$BIN_DIR/portfolio.new" "$BIN_DIR/portfolio"
rm -rf "$STAGE"; trap - EXIT
ok "the portfolio command is installed in $BIN_DIR"

# --------------------------------------------------------------------------
if [ "$TOKEN_STDIN" = "1" ]; then
  TOKEN=""
  if [ -r /dev/tty ]; then IFS= read -r -s TOKEN < /dev/tty || TOKEN=""; else IFS= read -r -s TOKEN || TOKEN=""; fi
  printf '\n' > /dev/tty 2>/dev/null || true
  [ -n "$TOKEN" ] && export PORTFOLIO_GHCR_TOKEN="$TOKEN"
fi

export PORTFOLIO_UNATTENDED="$UNATTENDED"
export PORTFOLIO_DOMAIN="$DOMAIN"
export PORTFOLIO_CERT_EMAIL="$CERT_EMAIL"
export PORTFOLIO_PORT="$PORT"
export PORTFOLIO_ADMIN_USER="$ADMIN_USER"
export PORTFOLIO_ADMIN_EMAIL="$ADMIN_EMAIL"
export PORTFOLIO_ADMIN_PASSWORD="$ADMIN_PASSWORD"
case "$MODE" in
  source) export PORTFOLIO_IMAGE_MODE="source";;
  registry) export PORTFOLIO_IMAGE_MODE="registry"; export PORTFOLIO_ALLOW_SOURCE_FALLBACK="0";;
  *) unset PORTFOLIO_IMAGE_MODE || true;;
esac

if [ "$COMMAND" = "none" ]; then
  printf '\n%sReady.%s Run %sportfolio%s to open the menu.\n\n' "$C_GREEN" "$C_RESET" "$C_BOLD" "$C_RESET"
  exit 0
fi

printf '\n%sReady.%s Starting %s...\n\n' "$C_GREEN" "$C_RESET" "$COMMAND"
exec bash "$INSTALL_DIR/scripts/install.sh" "$COMMAND"
