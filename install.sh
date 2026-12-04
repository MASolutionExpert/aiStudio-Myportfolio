#!/usr/bin/env bash
set -Eeuo pipefail
REPO="MASolutionExpert/aiStudio-Myportfolio"
INSTALL_DIR="/opt/portfolio"
API="https://api.github.com/repos/$REPO"
RAW="https://raw.githubusercontent.com/$REPO"
STAGE="$(mktemp -d /tmp/portfolio-bootstrap.XXXXXX)"
trap 'rm -rf "$STAGE"' EXIT
log(){ printf '\n[portfolio setup] %s\n' "$*"; }
die(){ printf '\n[portfolio setup] ERROR: %s\n' "$*" >&2; exit 1; }
[ "$(id -u)" -eq 0 ] || die "Run with sudo: sudo bash /tmp/portfolio-install.sh"
[ -t 1 ] || die "Run this installer from an interactive terminal."
command -v apt-get >/dev/null 2>&1 || die "Ubuntu/Debian with apt is required."
export DEBIAN_FRONTEND=noninteractive
log "Preparing secure download tools..."
apt-get update
apt-get install -y ca-certificates curl jq
log "Finding the latest CI-passed test candidate..."
RELEASES="$(curl --retry 3 --connect-timeout 10 -fsSL "$API/releases?per_page=100")" || die "GitHub Releases API is unavailable."
TAG="$(printf '%s' "$RELEASES" | jq -r '[.[] | select(.prerelease == true and .draft == false) | select(.tag_name | test("^v[0-9]+\\.[0-9]+\\.[0-9]+-rc\\.[0-9]+$")) | select(any(.assets[]?; .name == "portfolio-bundle.sha256"))] | sort_by(.published_at) | last | .tag_name // empty')"
[ -n "$TAG" ] || die "No tested candidate release is available yet. Wait for GitHub Actions to finish."
RELEASE="$(curl --retry 3 --connect-timeout 10 -fsSL "$API/releases/tags/$TAG")" || die "Could not read release metadata for $TAG."
MANIFEST_URL="$(printf '%s' "$RELEASE" | jq -r '.assets[]? | select(.name == "portfolio-bundle.sha256") | .browser_download_url' | head -n 1)"
[ -n "$MANIFEST_URL" ] || die "Release $TAG has no checksum manifest. Refusing an unverified installation."
FILES=(scripts/prerequisites.sh scripts/install.sh scripts/portfolio-tui.sh scripts/backup.sh scripts/restore-test.sh docker-compose.yml deploy/nginx/portfolio.conf.template)
mkdir -p "$STAGE/scripts" "$STAGE/deploy/nginx"
log "Downloading versioned installer bundle ($TAG)..."
curl --retry 3 --connect-timeout 10 -fL "$MANIFEST_URL" -o "$STAGE/portfolio-bundle.sha256"
for file in "${FILES[@]}"; do
  grep -Fq "  $file" "$STAGE/portfolio-bundle.sha256" || die "Checksum manifest is missing required file: $file."
  mkdir -p "$STAGE/$(dirname "$file")"
  curl --retry 3 --connect-timeout 10 -fsSL "$RAW/$TAG/$file" -o "$STAGE/$file" || die "Could not download $file from $TAG."
done
log "Verifying SHA-256 checksums before installing..."
(cd "$STAGE" && sha256sum -c portfolio-bundle.sha256) || die "Bundle checksum verification failed. Nothing was installed."
log "Installing and checking server prerequisites..."
bash "$STAGE/scripts/prerequisites.sh"
mkdir -p "$INSTALL_DIR/scripts" "$INSTALL_DIR/deploy/nginx"
for file in "${FILES[@]}"; do install -m 0644 "$STAGE/$file" "$INSTALL_DIR/$file"; done
chmod 0755 "$INSTALL_DIR/scripts/"*.sh
cat > /usr/local/bin/portfolio <<'LAUNCHER'
#!/usr/bin/env bash
if [ "$(id -u)" -eq 0 ]; then
  exec bash /opt/portfolio/scripts/install.sh "$@"
fi
if ! command -v sudo >/dev/null 2>&1; then
  echo "sudo is required to manage the portfolio server." >&2
  exit 1
fi
exec sudo bash /opt/portfolio/scripts/install.sh "$@"
LAUNCHER
chmod 0755 /usr/local/bin/portfolio
log "Server prerequisites are ready. Opening the main menu..."
log "After this setup, simply run: portfolio"
rm -rf "$STAGE"
trap - EXIT
exec bash "$INSTALL_DIR/scripts/install.sh" menu
