#!/usr/bin/env bash
# lib/menu.sh — the interactive console.
#
# Pure ANSI: no dialog/whiptail dependency, so it looks the same on a minimal Ubuntu VPS.
# Selection works with number keys AND arrow keys + Enter; on a dumb terminal it degrades
# to a plain numbered prompt.

MENU_ITEMS=(
  "Install or reconfigure the whole stack"
  "Update to the newest build from main"
  "Status: containers, images, endpoints, versions"
  "Logs: application, nginx, installer"
  "Doctor: full read-only diagnostics report"
  "Database: backup, restore, integrity check"
  "Domain, HTTPS certificate and firewall"
  "GitHub access: inspect, replace or remove the stored token"
  "Rollback to the previous image"
  "Container controls: start, stop, restart, shell"
  "Edit advanced settings (.env)"
  "Uninstall the stack (keeps data unless you confirm twice)"
  "Quit"
)

menu_descriptions=(
  "first run: everything from Docker to TLS. Asks for the token once"
  "git pull + newest ghcr.io image + migrations, with a backup first"
  "what is running right now, and is it healthy"
  "tail the three log sources separately"
  "network, registry auth, containers, endpoints, nginx, certificates"
  "safe online snapshot, restore from an archive, PRAGMA integrity_check"
  "point a domain, issue/renew Let's Encrypt, manage UFW"
  "token lives in $CREDENTIALS_FILE (0600) and is never printed"
  "pick the previously installed image and switch back to it"
  "start / stop / restart the compose stack or open a shell in the app"
  "port, cache TTL, upload limit, seed switch, registry tag"
  "stop containers and remove the stack; volumes are kept by default"
  "leave the console; nothing is changed"
)

# ------------------------------------------------------------- rendering ----
menu_render() {
  local i width=62
  clear 2>/dev/null || printf '\033[2J\033[H'
  printf '\n'
  printf '%s\n' "${C_CYA}  ┌${C_DIM}$(printf '─%.0s' $(seq 1 $width))${C_CYA}┐${C_RST}"
  printf '%s\n' "${C_CYA}  │${C_RST}  ${C_BLD}Portfolio CMS — deployment console${C_RST}${C_DIM}  v${SCRIPT_VERSION}${C_RST}          ${C_CYA}│${C_RST}"
  printf '%s\n' "${C_CYA}  └${C_DIM}$(printf '─%.0s' $(seq 1 $width))${C_CYA}┘${C_RST}"
  printf '\n'
  for i in "${!MENU_ITEMS[@]}"; do
    local n=$((i+1)) line
    if [ "$n" -lt 10 ]; then n=" $n"; fi
    if [ "$i" -eq "$MENU_CURSOR" ]; then
      line="${C_CYA} ██ ${C_RST}${C_BLD}$(printf '%2s' "$n")  ${MENU_ITEMS[$i]}${C_RST}"
    else
      line="${C_DIM}    ${C_RST}${C_DIM}$(printf '%2s' "$n")  ${MENU_ITEMS[$i]}${C_RST}"
    fi
    printf '%s\n' "$line"
    [ -n "${menu_descriptions[$i]:-}" ] && printf '%s\n' "${C_DIM}          ${menu_descriptions[$i]}${C_RST}"
  done
  printf '\n%s\n' "${C_DIM}  ↑/↓ to move · Enter to run · type a number to jump · q to quit${C_RST}"
  printf '%s' "${C_BLU}  › ${C_RST}"
}

menu_read_key() {
  local k rest rc=0
  IFS= read -r -s -n1 -t 60 k || rc=$?
  [ $rc -eq 142 ] && { printf '\n'; return 1; }   # idle timeout, redraw
  case "$k" in
    $'\033')
      IFS= read -r -s -n2 -t 1 rest || true
      case "$rest" in
        '[A') MENU_UP=1; return 0 ;;
        '[B') MENU_DOWN=1; return 0 ;;
      esac ;;
    ""|'
') MENU_ENTER=1; return 0 ;;
    [0-9]) MENU_DIGIT="$k"; return 0 ;;
    [Jj]) MENU_DOWN=1; return 0 ;;
    [Kk]) MENU_UP=1; return 0 ;;
    q|Q) MENU_QUIT=1; return 0 ;;
    *) return 1 ;;
  esac
  return 0
}

menu_select() {
  # Echo the chosen index (0-based), or 255 on quit.
  local count=${#MENU_ITEMS[@]}
  MENU_CURSOR="${MENU_LAST:-0}"
  while :; do
    MENU_UP=0; MENU_DOWN=0; MENU_ENTER=0; MENU_DIGIT=""; MENU_QUIT=0
    menu_render
    menu_read_key || continue
    if [ "${MENU_QUIT:-0}" = 1 ]; then printf '%s\n' 255; return 0; fi
    [ "${MENU_UP:-0}" = 1 ]   && { MENU_CURSOR=$(( (MENU_CURSOR + count - 1) % count )); continue; }
    [ "${MENU_DOWN:-0}" = 1 ] && { MENU_CURSOR=$(( (MENU_CURSOR + 1) % count )); continue; }
    if [ -n "$MENU_DIGIT" ]; then
      local target=$((MENU_DIGIT-1))
      if [ "$target" -ge 0 ] && [ "$target" -lt "$count" ]; then MENU_CURSOR=$target; MENU_ENTER=1; else continue; fi
    fi
    [ "${MENU_ENTER:-0}" = 1 ] && { MENU_LAST=$MENU_CURSOR; printf '%s\n' "$MENU_CURSOR"; return 0; }
  done
}

ask_confirm() { # ask_confirm "question" [default Y|N]
  local q="$1" def="${2:-N}" ans
  if [ "${ASK_YES:-0}" -eq 1 ]; then [ "$def" = "Y" ]; return $?; fi
  printf '%s' "${C_YEL}${q} [${def}] ${C_RST}"; read -r ans; ans="${ans:-$def}"
  [ "${ans^^}" = "Y" ]
}

# -------------------------------------------------------------- dispatch ----
menu_run() {
  local idx
  while :; do
    idx="$(menu_select)"
    [ "$idx" = 255 ] && { printf '\n%s\n' "${C_DIM}Bye.${C_RST}"; return 0; }
    clear 2>/dev/null || true
    printf '\n%s\n' "${C_BLD}${C_CYA} ▸ ${MENU_ITEMS[$idx]}${C_RST}\n"
    case "$idx" in
      0) action_install ;;
      1) action_update ;;
      2) action_status ;;
      3) action_logs ;;
      4) action_doctor ;;
      5) action_database ;;
      6) action_network ;;
      7) action_token ;;
      8) action_rollback ;;
      9) action_containers ;;
      10) action_edit_env ;;
      11) action_uninstall ;;
      12) return 0 ;;
    esac
    pause_key
  done
}
