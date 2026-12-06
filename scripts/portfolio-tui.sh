#!/usr/bin/env bash
# Portfolio interactive menu.
#
# Every entry maps to a management command; nothing here touches the data
# volumes directly. The menu only shows what the operator needs to decide.
set -uo pipefail

ROOT="${PORTFOLIO_INSTALL_DIR:-/opt/portfolio}"
INSTALLER="$ROOT/scripts/install.sh"
ENV_FILE="$ROOT/.env"
STATE_DIR="${PORTFOLIO_STATE_DIR:-/var/lib/portfolio}"

if [ ! -f "$INSTALLER" ]; then
  INSTALLER="${BASH_SOURCE[0]%/*}/install.sh"
fi
[ -f "$INSTALLER" ] || { echo "The portfolio manager is not installed at $INSTALLER. Run the one-line installer first." >&2; exit 1; }

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C_RESET=$'\033[0m'; C_DIM=$'\033[2m'; C_BOLD=$'\033[1m'
  C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'; C_CYAN=$'\033[36m'
else
  C_RESET=""; C_DIM=""; C_BOLD=""; C_GREEN=""; C_YELLOW=""; C_CYAN=""
fi

run(){
  if [ ! -f "$INSTALLER" ]; then
    printf '  %sThe portfolio manager is missing at %s.%s\n' "$C_YELLOW" "$INSTALLER" "$C_RESET"
    printf '  Re-run the one-line installer to install the management scripts again.\n'
    return 1
  fi
  local code
  if [ "$(id -u)" -eq 0 ]; then bash "$INSTALLER" "$@"; code=$?; else
    if command -v sudo >/dev/null 2>&1; then sudo bash "$INSTALLER" "$@"; code=$?; else
      code=127
    fi
  fi
  if [ "$code" -ne 0 ]; then
    printf '  %s"portfolio %s" failed with exit code %s%s\n' "$C_YELLOW" "$*" "$code" "$C_RESET"
  fi
  return $code
  printf '  %sThis action needs root and sudo is not installed on this server.%s\n' "$C_YELLOW" "$C_RESET"
  printf '  Run: sudo bash %s %s\n' "$INSTALLER" "$*"
  return 1
}
pause(){ printf '\n'; read -r -p "Press Enter to return to the menu... " _ || true; }
env_value(){ grep -m1 "^$1=" "$ENV_FILE" 2>/dev/null | cut -d= -f2- || true; }

banner(){
  clear 2>/dev/null || true
  printf '%s' "$C_CYAN"
  cat <<'BANNER'
 ╔════════════════════════════════════════════════════════════════╗
 ║   PORTFOLIO  ·  server manager                                 ║
 ╚════════════════════════════════════════════════════════════════╝
BANNER
  printf '%s' "$C_RESET"
}

summary(){
  if [ -f "$ENV_FILE" ]; then
    local release image state port
    release="$(env_value PORTFOLIO_RELEASE)"
    image="$(env_value PORTFOLIO_IMAGE)"
    state="$(env_value PORTFOLIO_INSTALL_STATE)"
    port="$(env_value HOST_PORT)"
    printf '  %-14s%s\n' "Release" "${release:-unknown}"
    printf '  %-14s%s\n' "Image" "${image:-unknown}"
    printf '  %-14s%s\n' "State" "${state:-unknown}"
    printf '  %-14s%s\n' "Image source" "$(env_value PORTFOLIO_IMAGE_MODE)"
    printf '  %-14s%s\n' "Port" "${port:-3000}"
    if curl -fsS --max-time 4 "http://127.0.0.1:${port:-3000}/api/readyz" 2>/dev/null | grep -q '"status":"ready"'; then
      printf '  %-14s%shealthy%s\n' "Health" "$C_GREEN" "$C_RESET"
    else
      printf '  %-14s%snot ready%s\n' "Health" "$C_YELLOW" "$C_RESET"
    fi
    local last
    last="$(ls -1t "$STATE_DIR"/backups/portfolio-backup-*.tar.gz 2>/dev/null | head -n1 || true)"
    printf '  %-14s%s\n' "Last backup" "${last:-none}"
  else
    printf '  %-14s%snot installed yet%s\n' "Status" "$C_YELLOW" "$C_RESET"
  fi
  printf '\n'
}

menu(){
  while true; do
    banner
    summary
    cat <<'MENU'
   1) Install
   2) Update to the newest tested candidate
   3) Downgrade to the latest Stable release
   4) Status / health
   5) Live application logs
   6) Diagnostics report (review it before sharing)
   7) Backup now
   8) Restore the database from a backup
   9) Release list
  10) Repair / resume incomplete installation
  11) Roll back the deployment configuration
  12) Image source (registry pull or source build)
  13) Exit
MENU
    printf '\n'
    read -r -p "Select an option [1-13]: " choice || exit 0
    case "$choice" in
      1) run install || true; pause;;
      2) run update || true; pause;;
      3)
        printf '\n%sThis switches the application image to the latest Stable release.%s\n' "$C_BOLD" "$C_RESET"
        printf '%sDatabase schema rollback is not automatic - a verified backup is taken first.%s\n\n' "$C_DIM" "$C_RESET"
        read -r -p "Continue? [y/N]: " yes || true
        [[ "$yes" =~ ^[Yy]$ ]] && run downgrade || true
        pause;;
      4) run status || true; run doctor || true; pause;;
      5) run logs || true; pause;;
      6) run diagnostics || true; pause;;
      7) run backup || true; pause;;
      8) run restore || true; pause;;
      9) run list || true; pause;;
      10) run repair || true; pause;;
      11)
        printf '\n%sThis restores the previous image and configuration.%s\n' "$C_BOLD" "$C_RESET"
        printf '%sThe database is not rolled back automatically.%s\n\n' "$C_DIM" "$C_RESET"
        read -r -p "Continue? [y/N]: " yes || true
        [[ "$yes" =~ ^[Yy]$ ]] && run rollback || true
        pause;;
      12)
        printf '\n%sThe registry mode pulls the image CI built; the source mode builds the released source here.\n%s\n\n' "$C_DIM" "$C_RESET"
        run mode || true
        pause;;
      13|0|q|Q) exit 0;;
      *) printf 'Invalid selection.\n'; sleep 1;;
    esac
  done
}

if [ "${PORTFOLIO_TUI_TEST:-0}" = "1" ]; then
  banner
  cat <<'MENU'
   1) Install
   2) Update to the newest tested candidate
   3) Downgrade to the latest Stable release
   4) Status / health
   5) Live application logs
   6) Diagnostics report (review it before sharing)
   7) Backup now
   8) Restore the database from a backup
   9) Release list
  10) Repair / resume incomplete installation
  11) Roll back the deployment configuration
  12) Image source (registry pull or source build)
  13) Exit
MENU
  exit 0
fi

menu
