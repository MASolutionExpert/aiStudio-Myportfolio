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

portfolio_apt_update_without_docker(){
  local stage sources parts file base rc=0
  stage="$(mktemp -d /tmp/portfolio-apt.XXXXXX)"
  sources="$stage/sources.list"; parts="$stage/sources.list.d"; mkdir -p "$parts"
  if [ -f /etc/apt/sources.list ]; then
    awk 'BEGIN{IGNORECASE=1} !/download\.docker\.com|apt\.dockerproject\.org/' /etc/apt/sources.list > "$sources"
  else : > "$sources"; fi
  if [ -d /etc/apt/sources.list.d ]; then
    while IFS= read -r -d '' file; do
      base="$(basename "$file")"
      case "$base" in
        *.list) awk 'BEGIN{IGNORECASE=1} !/download\.docker\.com|apt\.dockerproject\.org/' "$file" > "$parts/$base" ;;
        *.sources) awk 'BEGIN{IGNORECASE=1; RS=""; ORS="\n\n"} !/download\.docker\.com|apt\.dockerproject\.org/ {print}' "$file" > "$parts/$base" ;;
        *) cp -a "$file" "$parts/$base" ;;
      esac
    done < <(find /etc/apt/sources.list.d -maxdepth 1 -type f -print0)
  fi
  if ! grep -qiE '^[[:space:]]*deb[[:space:]]' "$sources" && ! grep -RqiE '^[[:space:]]*(deb|Types:)' "$parts" 2>/dev/null; then
    rm -rf "$stage"; die "No Ubuntu/Debian package sources were found."
  fi
  if apt-get -o "Dir::Etc::sourcelist=$sources" -o "Dir::Etc::sourceparts=$parts" -o APT::Get::List-Cleanup=0 update; then rc=0; else rc=$?; fi
  rm -rf "$stage"; return "$rc"
}

[ "$(id -u)" -eq 0 ] || die "Run with sudo: sudo bash /tmp/portfolio-install.sh"
[ -t 1 ] || die "Run this installer from an interactive terminal."
command -v apt-get >/dev/null 2>&1 || die "Ubuntu/Debian with apt is required."
export DEBIAN_FRONTEND=noninteractive
log "Checking secure download tools..."
missing=()
for tool in curl jq sha256sum; do command -v "$tool" >/dev/null 2>&1 || missing+=("$tool"); done
if [ "${#missing[@]}" -gt 0 ]; then
  portfolio_apt_update_without_docker || die "Could not refresh Ubuntu package indexes (Docker's third-party source was excluded)."
  apt-get install -y ca-certificates curl jq coreutils
fi
for tool in curl jq sha256sum; do command -v "$tool" >/dev/null 2>&1 || die "Required download tool is missing: $tool"; done

log "Finding the latest CI-passed test candidate..."
RELEASES="$(curl --retry 3 --connect-timeout 10 -fsSL "$API/releases?per_page=100")" || die "GitHub Releases API is unavailable."
TAG="$(printf '%s' "$RELEASES" | jq -r '[.[] | select(.prerelease == true and .draft == false) | select(.tag_name | test("^v[0-9]+\\.[0-9]+\\.[0-9]+-rc\\.[0-9]+$")) | select(any(.assets[]?; .name == "portfolio-bundle.sha256"))] | sort_by(.published_at) | last | .tag_name // empty')"
[ -n "$TAG" ] || die "No tested candidate release is available yet. Wait for GitHub Actions to finish."
RELEASE="$(curl --retry 3 --connect-timeout 10 -fsSL "$API/releases/tags/$TAG")" || die "Could not read release metadata for $TAG."
MANIFEST_URL="$(printf '%s' "$RELEASE" | jq -r '.assets[]? | select(.name == "portfolio-bundle.sha256") | .browser_download_url' | head -n 1)"
[ -n "$MANIFEST_URL" ] || die "Release $TAG has no checksum manifest. Refusing an unverified installation."
FILES=(scripts/apt-safe.sh scripts/prerequisites.sh scripts/install.sh scripts/portfolio-tui.sh scripts/backup.sh scripts/restore-test.sh docker-compose.yml deploy/nginx/portfolio.conf.template)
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
for file in "${FILES[@]}"; do
  if [[ "$file" == scripts/*.sh ]]; then install -m 0755 "$STAGE/$file" "$INSTALL_DIR/$file"; else install -m 0644 "$STAGE/$file" "$INSTALL_DIR/$file"; fi
done
cat > /usr/local/bin/portfolio <<'LAUNCHER'
#!/usr/bin/env bash
if [ "$(id -u)" -eq 0 ]; then exec bash /opt/portfolio/scripts/install.sh "$@"; fi
command -v sudo >/dev/null 2>&1 || { echo "sudo is required to manage the portfolio server." >&2; exit 1; }
exec sudo bash /opt/portfolio/scripts/install.sh "$@"
LAUNCHER
chmod 0755 /usr/local/bin/portfolio
log "Server prerequisites are ready. Opening the main menu..."
log "After this setup, simply run: portfolio"
rm -rf "$STAGE"; trap - EXIT
exec bash "$INSTALL_DIR/scripts/install.sh" menu
