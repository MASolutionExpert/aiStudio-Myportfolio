#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="/opt/portfolio"
INSTALLER="$ROOT/scripts/install.sh"
if [ ! -f "$INSTALLER" ]; then
  INSTALLER="${BASH_SOURCE[0]%/*}/install.sh"
fi
run(){ if [ "$(id -u)" -eq 0 ]; then bash "$INSTALLER" "$@"; else sudo bash "$INSTALLER" "$@"; fi; }
pause(){ printf '\n'; read -r -p "Press Enter to return to the menu..." _; }
header(){
  clear 2>/dev/null || true
  printf '\033[1;36m'
  cat <<'EOF'
╔══════════════════════════════════════════════════════════════╗
║                 PORTFOLIO SERVER MANAGER                    ║
║             Interactive deployment & diagnostics           ║
╚══════════════════════════════════════════════════════════════╝
EOF
  printf '\033[0m'
}
menu(){
  while true; do
    header
    if [ -f "$ROOT/.env" ]; then
      printf '  Installed release: '
      grep '^PORTFOLIO_RELEASE=' "$ROOT/.env" | cut -d= -f2- || true
    else
      printf '  Status: Not installed\n'
    fi
    cat <<'EOF'

  1) Install
  2) Update to latest tested version
  3) Downgrade to latest stable version
  4) Status / health
  5) Live application logs
  6) Diagnostics report (safe to share after review)
  7) Backup now
  8) List available releases
  9) Roll back deployment configuration
 10) Repair / resume incomplete installation
  0) Exit
EOF
    printf '\n'
    read -r -p "Select an option [0-10]: " choice || exit 0
    case "$choice" in
      1) run install || true; pause;;
      2) run update || true; pause;;
      3) printf '\nThis switches the application image to the latest Stable release.\nDatabase schema rollback is not automatic.\n'; read -r -p "Continue? [y/N] " yes; [[ "$yes" =~ ^[Yy]$ ]] && run downgrade || true; pause;;
      4) run status || true; run doctor || true; pause;;
      5) run logs || true; pause;;
      6) run diagnostics || true; pause;;
      7) run backup || true; pause;;
      8) run list || true; pause;;
      9) printf '\nRestores previous image/config snapshot only; database restore may be needed.\n'; read -r -p "Continue? [y/N] " yes; [[ "$yes" =~ ^[Yy]$ ]] && run rollback || true; pause;;
     10) run repair || true; pause;;
      0) exit 0;;
      *) printf 'Invalid selection.\n'; sleep 1;;
    esac
  done
}
if [ "${PORTFOLIO_TUI_TEST:-0}" = "1" ]; then
  header
  cat <<'EOF'

  1) Install
  2) Update to latest tested version
  3) Downgrade to latest stable version
  4) Status / health
  5) Live application logs
  6) Diagnostics report (safe to share after review)
  7) Backup now
  8) List available releases
  9) Roll back deployment configuration
 10) Repair / resume incomplete installation
  0) Exit
EOF
  exit 0
fi

menu
