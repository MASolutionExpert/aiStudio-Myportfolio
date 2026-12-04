#!/usr/bin/env bash
set -Eeuo pipefail

REPO="MASolutionExpert/aiStudio-Myportfolio"
INSTALL_DIR="/opt/portfolio"

if [ "$(id -u)" -ne 0 ]; then
  echo "Run this installer with sudo." >&2
  exit 1
fi

if ! command -v curl >/dev/null 2>&1 || ! command -v jq >/dev/null 2>&1; then
  apt-get update
  DEBIAN_FRONTEND=noninteractive apt-get install -y ca-certificates curl jq
fi

echo "[portfolio] Finding the latest CI-passed candidate..."
RELEASES="$(curl -fsSL "https://api.github.com/repos/$REPO/releases?per_page=100")"
TAG="$(printf '%s' "$RELEASES" | jq -r '[.[] | select(.prerelease == true and .draft == false) | select(.tag_name | test("^v[0-9]+\\.[0-9]+\\.[0-9]+-rc\\.[0-9]+$"))] | sort_by(.published_at) | last | .tag_name // empty')"
[ -n "$TAG" ] || { echo "[portfolio] No tested candidate release is available yet." >&2; exit 1; }

BASE="https://raw.githubusercontent.com/$REPO/$TAG"
STAGE="$(mktemp -d /tmp/portfolio-bootstrap.XXXXXX)"
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$INSTALL_DIR/scripts"

curl -fsSL "$BASE/scripts/install.sh" -o "$STAGE/install.sh"
curl -fsSL "$BASE/scripts/portfolio-tui.sh" -o "$STAGE/portfolio-tui.sh"
curl -fsSL "$BASE/scripts/backup.sh" -o "$STAGE/backup.sh"
chmod 755 "$STAGE/"*.sh
mv "$STAGE/install.sh" "$INSTALL_DIR/scripts/install.sh"
mv "$STAGE/portfolio-tui.sh" "$INSTALL_DIR/scripts/portfolio-tui.sh"
mv "$STAGE/backup.sh" "$INSTALL_DIR/scripts/backup.sh"

echo "[portfolio] Starting interactive installer from tested release $TAG"
exec bash "$INSTALL_DIR/scripts/install.sh" menu
