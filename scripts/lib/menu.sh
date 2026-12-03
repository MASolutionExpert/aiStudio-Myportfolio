#!/usr/bin/env bash
# lib/menu.sh — the interactive console.
#
# Two rules this file exists to enforce:
#   1. NEVER render the UI through a captured command substitution. An earlier version did
#      `idx="$(menu_select)"`, so every screen was captured into a variable and the operator
#      saw a blank terminal with only the trailing prompt. Rendering goes to the terminal;
#      the choice is returned in the global MENU_CHOICE.
#   2. NEVER read the keyboard from plain stdin, because install/update/log flows are also
#      run through pipes. All interactive reads use /dev/tty when it exists.

MENU_CHOICE=-1
MENU_CURSOR=0
MENU_LAST=0

tty_dev() {
  # Test/CI hook: force where keystrokes come from (used by the scripted session test).
  # NOTE: must stay INSIDE the function — a stray top-level `return` here once aborted the
  # sourcing of this whole file, so no menu function was ever defined.
  if [ -n "${PORTFOLIO_UI_TTY:-}" ]; then printf '%s' "$PORTFOLIO_UI_TTY"; return 0; fi
  if [ -t 0 ] && [ -t 1 ]; then printf '%s' "/dev/tty"; return 0; fi
  if [ -e /dev/tty ] && [ -r /dev/tty ] && [ -w /dev/tty ]; then printf '%s' "/dev/tty"; return 0; fi
  printf '%s' "-"
}

ui_read() { # ui_read VARNAME [PROMPT] [TIMEOUT_SECONDS] [DEFAULT] — reads a line
  local __var="$1" prompt="${2:-}" tmo="${3:-0}" def="${4:-}" __dev __val=""
  __dev="$(tty_dev)"
  [ -n "$prompt" ] && printf '%s' "$prompt"
  if [ "$__dev" = "-" ]; then
    printf '\n%s\n' "${C_DIM}(no terminal available — using default: ${def:-<none>})${C_RST}"
    printf -v "$__var" '%s' "$def"
    return 1
  fi
  if [ "$tmo" -gt 0 ] 2>/dev/null; then
    IFS= read -r -t "$tmo" __val <"$__dev" || { printf -v "$__var" '%s' "$def"; return 1; }
  else
    IFS= read -r __val <"$__dev" || { printf -v "$__var" '%s' "$def"; return 1; }
  fi
  printf -v "$__var" '%s' "${__val:-$def}"
  return 0
}

ui_secret() { # ui_secret VARNAME [PROMPT] — hidden input, never echoed
  local __var="$1" prompt="${2:-}" __dev __val=""
  __dev="$(tty_dev)"
  [ -n "$prompt" ] && printf '%s' "$prompt"
  if [ "$__dev" = "-" ]; then printf '\n%s\n' "${C_DIM}(no terminal — cannot ask for a secret)${C_RST}"; return 1; fi
  IFS= read -r -s __val <"$__dev" || { printf '\n'; return 1; }
  printf '\n'
  printf -v "$__var" '%s' "$__val"
  return 0
}

ask_confirm() { # ask_confirm "question" [Y|N] -> exit status
  local q="$1" def="${2:-N}" ans
  if [ "${ASK_YES:-0}" -eq 1 ]; then [ "${def^^}" = "Y" ]; return $?; fi
  ui_read ans "${C_YEL}${q} [${def}]: ${C_RST}" 0 "$def" || true
  case "${ans:-$def}" in [Yy]*) return 0 ;; *) return 1 ;; esac
}

pause_key() {
  [ "${ASK_YES:-0}" -eq 1 ] && return 0
  local dev; dev="$(tty_dev)"
  [ "$dev" = "-" ] && return 0
  printf '\n%s' "${C_DIM}Press Enter to return to the menu (q quits)…${C_RST}"
  local k; IFS= read -r -n1 k <"$dev" || true
  printf '\n'
  [ "$k" = "q" ] && return 200
  return 0
}

# ------------------------------------------------------------- items --------
MENU_ITEMS=(
  "Install or reconfigure the whole stack"
  "Update to the newest build from main"
  "Status: containers, endpoints, versions"
  "Logs: application, nginx, installer"
  "Doctor: read-only diagnostics report"
  "Database: backup, restore, integrity check"
  "Domain, HTTPS certificate, firewall"
  "GitHub access: inspect / replace / remove token"
  "Rollback to a previous image"
  "Containers: start, stop, restart, shell, prune"
  "Edit .env settings and re-apply"
  "Uninstall the stack"
  "Quit"
)
menu_descriptions=(
  "Docker, source, secrets, image, nginx, TLS, admin account — one pass"
  "backup, git pull, pull :latest, migrate, restart"
  "what is running now and whether it is healthy"
  "follow or dump the three log sources"
  "network, registry auth, compose, containers, endpoints, nginx, certificates"
  "online WAL snapshot, restore, integrity check, row counts"
  "change domain, issue or renew certificate, inspect firewall and DNS"
  "token status, verify, replace, or delete it from this server"
  "switch back to an image that was installed before"
  "basic lifecycle plus a shell inside the app container"
  "advanced settings with a text editor, then recreate containers"
  "removes containers; data volumes are kept unless confirmed twice"
  "leave the console; nothing is changed"
)

# ------------------------------------------------------------ rendering -----
menu_render_text() {
  local i n width=${1:-64}
  printf '\033[2J\033[H' 2>/dev/null || clear 2>/dev/null || true
  printf '\n%s\n' "${C_CYA}${C_BLD}  Portfolio CMS — deployment console${C_RST}${C_DIM}  v${SCRIPT_VERSION:-dev}${C_RST}"
  printf '%s\n' "${C_DIM}  $(printf '─%.0s' $(seq 1 $width))${C_RST}"
  for i in "${!MENU_ITEMS[@]}"; do
    n=$((i+1))
    if [ "$i" -eq "$MENU_CURSOR" ]; then
      printf '%s\n' "${C_CYA} ▸$(printf '%3s' "$n")${C_RST}  ${C_BLD}${MENU_ITEMS[$i]}${C_RST}"
      printf '%s\n' "${C_DIM}      ${menu_descriptions[$i]}${C_RST}"
    else
      printf '%s\n' "${C_DIM}   $(printf '%3s' "$n")   ${MENU_ITEMS[$i]}${C_RST}"
    fi
  done
  printf '%s\n' "${C_DIM}  $(printf '─%.0s' $(seq 1 $width))${C_RST}"
  printf '%s' "${C_BLU}  number or ↑↓+Enter (q quits) > ${C_RST}"
}

# read one keypress from the tty. Exit codes: 0 = recognised key (sets menu_key),
# 1 = unrecognised (safe to redraw), 2 = EOF/timeout/no tty (the caller must stop, otherwise
# a dead stdin turns into a hot redraw loop — that happened once and filled the screen).
menu_key=""
menu_read_key() {
  local k rest="" dev
  dev="$(tty_dev)"
  [ "$dev" = "-" ] && return 2
  IFS= read -r -s -n1 -t 120 k <"$dev" || return 2
  if [ "$k" = $'\033' ]; then
    IFS= read -r -s -n2 -t 2 rest <"$dev" || return 2
    case "$rest" in
      '[A'|'OA') menu_key="up";   return 0 ;;
      '[B'|'OB') menu_key="down"; return 0 ;;
    esac
    menu_key=""; return 1
  fi
  case "$k" in
    ""|'
') menu_key="enter" ;;
    q|Q) menu_key="quit" ;;
    [0-9]) menu_key="num:$k" ;;
    k|K) menu_key="up" ;;
    j|J) menu_key="down" ;;
    *) menu_key=""; return 1 ;;
  esac
  return 0
}

menu_select_text() {
  local count=${#MENU_ITEMS[@]} target rc guard=0 repaint=1
  MENU_CURSOR="$MENU_LAST"
  [ "$MENU_CURSOR" -ge "$count" ] && MENU_CURSOR=0
  while :; do
    guard=$((guard+1))
    if [ "$guard" -gt 400 ]; then MENU_CHOICE=-1; return 1; fi   # never spin on dead input
    if [ "$repaint" = 1 ]; then menu_render_text; repaint=0; fi
    menu_read_key; rc=$?
    if [ "$rc" -eq 1 ]; then continue; fi        # stray key bytes: consume without redrawing
    if [ "$rc" -ne 0 ]; then MENU_CHOICE=-1; return 1; fi
    case "$menu_key" in
      up)    MENU_CURSOR=$(( (MENU_CURSOR + count - 1) % count )); repaint=1 ;;
      down)  MENU_CURSOR=$(( (MENU_CURSOR + 1) % count )); repaint=1 ;;
      quit)  MENU_CHOICE=-1; return 1 ;;
      enter) MENU_LAST=$MENU_CURSOR; MENU_CHOICE=$MENU_CURSOR; return 0 ;;
      num:*) target=$(( ${menu_key#num:} - 1 ))
             if [ "$target" -ge 0 ] && [ "$target" -lt "$count" ]; then
               MENU_LAST=$target; MENU_CHOICE=$target; return 0
             fi
             repaint=1 ;;
      *)     repaint=1 ;;
    esac
  done
}

# dialog/whiptail is the primary renderer: real keyboard handling, scroll, sizing.
menu_backend() {
  if [ -n "${MENU_BACKEND:-}" ]; then printf '%s' "$MENU_BACKEND"; return 0; fi
  local c
  for c in whiptail dialog; do
    if command -v "$c" >/dev/null 2>&1 && [ "$(tty_dev)" != "-" ]; then MENU_BACKEND="$c"; printf '%s' "$c"; return 0; fi
  done
  MENU_BACKEND=text; printf 'text'
}

menu_select_dialog() { # $1 = binary (whiptail|dialog)
  local tool="$1" count=${#MENU_ITEMS[@]} tag items=() h=22
  local i
  for i in "${!MENU_ITEMS[@]}"; do
    items+=("$((i+1))" "${MENU_ITEMS[$i]} — ${menu_descriptions[$i]}")
  done
  MENU_CHOICE=-1
  while :; do
    tag="$("$tool" --title "Portfolio CMS console v${SCRIPT_VERSION:-dev}" --menu \
      "Choose an operation:" "$h" 76 "$((${LINES:-25}-10))" "${items[@]}" 3>&1 1>&2 2>&3)" || return 1
    [ -z "$tag" ] && return 1
    if [ "$tag" -ge 1 ] 2>/dev/null && [ "$tag" -le "$count" ]; then
      MENU_CHOICE=$((tag-1)); MENU_LAST=$MENU_CHOICE; return 0
    fi
  done
}

# Renders the menu and sets MENU_CHOICE (0-based) or returns 1 on quit.
menu_select() {
  local backend; backend="$(menu_backend)"
  case "$backend" in
    whiptail|dialog) menu_select_dialog "$backend" ;;
    *)               menu_select_text ;;
  esac
}

# ------------------------------------------------------------ dispatch ------
menu_run() {
  if [ "$(tty_dev)" = "-" ]; then
    err "No terminal attached — this command cannot show an interactive menu."
    hint "Run a named action instead, e.g.:  sudo bash scripts/ubuntu.sh install"
    return 2
  fi
  local rc
  while :; do
    MENU_CHOICE=-1
    menu_select || { printf '\n%s\n' "${C_DIM}Bye.${C_RST}"; return 0; }
    hr
    MENU_CURRENT_ITEM="${MENU_ITEMS[$MENU_CHOICE]}"
    printf '%s\n%s\n\n' "${C_BLD}${C_CYA} ▸ ${MENU_CURRENT_ITEM}${C_RST}" "${C_DIM}$(printf '─%.0s' $(seq 1 60))${C_RST}"
    case "$MENU_CHOICE" in
      0)  action_install ;;
      1)  action_update ;;
      2)  action_status ;;
      3)  action_logs ;;
      4)  action_doctor ;;
      5)  action_database ;;
      6)  action_network ;;
      7)  action_token ;;
      8)  action_rollback ;;
      9)  action_containers ;;
      10) action_edit_env ;;
      11) action_uninstall ;;
      *)  return 0 ;;
    esac
    rc=$?
    [ $rc -eq 200 ] && return 0
    [ $rc -ne 0 ] && printf '\n%s\n' "${C_YEL}That action finished with a problem (exit $rc). Doctor lists the details.${C_RST}"
    pause_key || return 0
  done
}
