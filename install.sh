#!/usr/bin/env bash
# Portfolio — one-line installer for Ubuntu 22.04/24.04 and Debian 12/13.
#
#   curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/install.sh | sudo bash
#
# It prepares the server, downloads the newest CI-verified release bundle, checks
# every file against its SHA-256 manifest, installs the management scripts and
# opens the interactive menu.
#
# Options:
#   --channel=candidate|stable   which release line to install (default: candidate)
#   --release=vX.Y.Z-rc.N        install one exact release instead of the newest
#   --command=<menu|install|status|doctor>   what to run afterwards (default: menu)
#   --no-menu                    install the prerequisites and stop
#   --help                       show this help
set -Eeuo pipefail

REPO="MASolutionExpert/aiStudio-Myportfolio"
API="https://api.github.com/repos/$REPO"
RAW="https://raw.githubusercontent.com/$REPO"
FEED="https://github.com/$REPO/releases.atom"
# An optional token lifts the 60 requests per hour limit of the anonymous API.
GITHUB_TOKEN="${GITHUB_TOKEN:-${GH_TOKEN:-}}"
INSTALL_DIR="${INSTALL_DIR:-/opt/portfolio}"
BIN_DIR="${BIN_DIR:-/usr/local/bin}"
CHANNEL="candidate"
REQUESTED=""
COMMAND="menu"

FILES=(scripts/apt-safe.sh scripts/prerequisites.sh scripts/install.sh scripts/portfolio-tui.sh scripts/backup.sh scripts/restore-test.sh docker-compose.yml deploy/nginx/portfolio.conf.template)

step(){ printf '\n\033[1;36m[portfolio]\033[0m %s\n' "$*"; }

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

# The newest Stable release without the API: GitHub redirects /releases/latest to
# the newest non prerelease release.
latest_stable_tag(){
  curl --retry 3 --connect-timeout 10 -fsSL -o /dev/null -w '%{url_effective}' "https://github.com/$REPO/releases/latest" 2>/dev/null | sed 's|.*/||'
}

info(){ printf '       %s\n' "$*"; }
die(){ printf '\033[31m[portfolio] ERROR:\033[0m %s\n' "$*" >&2; exit 1; }

for arg in "$@"; do
  case "$arg" in
    --channel=*) CHANNEL="${arg#*=}" ;;
    --release=*) REQUESTED="${arg#*=}" ;;
    --command=*) COMMAND="${arg#*=}" ;;
    --no-menu) COMMAND="none" ;;
    --help|-h)
      sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'
      exit 0 ;;
    *) die "Unknown option: $arg" ;;
  esac
done

if [ "$(id -u)" -ne 0 ]; then
  command -v sudo >/dev/null 2>&1 || die "Run this installer with sudo."
  info "Re-running with sudo..."
  exec sudo -- bash "$0" "$@"
fi

if [ "$COMMAND" = "menu" ] && ! [ -t 0 ]; then
  die "The interactive menu needs a terminal. Run this command from an interactive shell, or use --no-menu."
fi

STAGE="$(mktemp -d /tmp/portfolio-bootstrap.XXXXXX)"
trap 'rm -rf "$STAGE"' EXIT

# ---------------------------------------------------------------------------
step "Preparing the download tools"
export DEBIAN_FRONTEND=noninteractive
missing=()
for tool in curl jq sha256sum; do command -v "$tool" >/dev/null 2>&1 || missing+=("$tool"); done
if [ "${#missing[@]}" -gt 0 ]; then
  apt-get update >/dev/null 2>&1 || true
  apt-get install -y ca-certificates curl jq coreutils >/dev/null 2>&1 || die "Could not install the download tools (curl, jq, coreutils)."
fi
for tool in curl jq sha256sum; do command -v "$tool" >/dev/null 2>&1 || die "Required tool missing: $tool"; done

# ---------------------------------------------------------------------------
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

info "Release: $TAG"

# ---------------------------------------------------------------------------
step "Downloading and verifying the release bundle"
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
info "All $(printf '%s' "${#FILES[@]}") files match their SHA-256 manifest."

# ---------------------------------------------------------------------------
step "Installing the server prerequisites"
bash "$STAGE/scripts/prerequisites.sh" || die "The server prerequisites could not be installed."

# ---------------------------------------------------------------------------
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
[ -f "\$MANAGER" ] || { echo "The portfolio manager is not installed. Run the one-line bootstrap first." >&2; exit 1; }
if [ "\$(id -u)" -eq 0 ]; then exec bash "\$MANAGER" "\$@"; fi
command -v sudo >/dev/null 2>&1 || { echo "sudo is required to manage the portfolio server." >&2; exit 1; }
exec sudo bash "\$MANAGER" "\$@"
LAUNCHER
chmod 0755 "$BIN_DIR/portfolio.new"
mv -f "$BIN_DIR/portfolio.new" "$BIN_DIR/portfolio"
info "Management scripts installed in $INSTALL_DIR, command: portfolio"

rm -rf "$STAGE"; trap - EXIT

if [ "$COMMAND" = "none" ]; then
  printf '\n\033[32m[portfolio]\033[0m Ready. Run \033[1mportfolio\033[0m to open the menu.\n\n'
  exit 0
fi

printf '\n\033[32m[portfolio]\033[0m Ready.\n\n'
exec bash "$INSTALL_DIR/scripts/install.sh" "$COMMAND"
