#!/usr/bin/env bash
set -Eeuo pipefail
REPO="MASolutionExpert/aiStudio-Myportfolio"
INSTALL_DIR="/opt/portfolio"
if [ "$(id -u)" -ne 0 ]; then echo "Run with sudo: curl ... | sudo bash" >&2; exit 1; fi
command -v curl >/dev/null 2>&1 || { apt-get update && apt-get install -y curl; }
mkdir -p "$INSTALL_DIR/scripts"
curl -fsSL "https://raw.githubusercontent.com/$REPO/main/scripts/install.sh" -o "$INSTALL_DIR/scripts/install.sh"
curl -fsSL "https://raw.githubusercontent.com/$REPO/main/scripts/portfolio-tui.sh" -o "$INSTALL_DIR/scripts/portfolio-tui.sh"
curl -fsSL "https://raw.githubusercontent.com/$REPO/main/scripts/backup.sh" -o "$INSTALL_DIR/scripts/backup.sh"
chmod 755 "$INSTALL_DIR/scripts/"*.sh
exec bash "$INSTALL_DIR/scripts/install.sh" menu
