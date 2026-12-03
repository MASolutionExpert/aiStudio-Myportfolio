#!/usr/bin/env bash
# lib/common.sh — logging, redaction, privilege and state helpers.
#
# Sourced by scripts/ubuntu.sh. Nothing here touches Docker, the network or apt, so the
# helpers stay unit-testable with `scripts/ubuntu.sh selftest`.
#
# Security rules enforced by this file:
#   * a secret must never reach the log, the terminal echo, or `ps`
#   * state lives in root-owned 0600 files only

# ---------------------------------------------------------------- palette ----
if [ -t 1 ] && [ "${TERM:-dumb}" != "dumb" ]; then
  C_RED=$'\033[0;31m'; C_GRN=$'\033[0;32m'; C_YEL=$'\033[1;33m'; C_BLU=$'\033[0;34m'
  C_CYA=$'\033[0;36m'; C_DIM=$'\033[2m'; C_BLD=$'\033[1m'; C_RST=$'\033[0m'
else
  C_RED=""; C_GRN=""; C_YEL=""; C_BLU=""; C_CYA=""; C_DIM=""; C_BLD=""; C_RST=""
fi
# aliases used across the modules (never assume they are set: `set -u` is on)
C_CYL="${C_CYL:-$C_CYA}"
C_BOLD="${C_BOLD:-$C_BLD}"
C_WS="${C_WS:-}"

CREDENTIALS_FILE="/etc/portfolio/credentials"
STATE_FILE="/etc/portfolio-deploy.state"

# ------------------------------------------------------------- redaction ----
redact() {
  # Replace anything that looks like a credential with a stable placeholder.
  # Handles GitHub PATs (gh[pousr]_), classic 40-char hex-ish tokens, JWTs, and k/v pairs.
  sed -E \
    -e 's/(gh[pousr]_)[A-Za-z0-9]{8,}/\1***REDACTED***/g' \
    -e 'sxhttps?://[^/@[:space:]]+:[^/@[:space:]]+@xhttps://***:***@xg' \
    -e 's/((GH|GITHUB|GHCR)[A-Z_]*TOKEN|PASSWORD|SECRET)[[:space:]]*=[[:space:]]*[^[:space:]]+/\1=***REDACTED***/gI' \
    -e 's/eyJ[A-Za-z0-9_.-]{10,}/***JWT***/g'
}

hide_argv() { # hide_argv "$@" -> printed form safe for logs
  local out=() a
  for a in "$@"; do out+=("$(printf '%s' "$a" | redact)"); done
  printf '%s' "${out[*]}"
}

_log_raw() {
  local msg="$*"
  printf '%s\n' "$msg"
  if [ -n "${LOG_FILE:-}" ] && { [ -w "${LOG_FILE}" ] || [ -w "$(dirname "$LOG_FILE")" ]; }; then
    printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$msg" >>"$LOG_FILE" 2>/dev/null || true
  fi
}

_log() { _log_raw "$(printf '%s' "$1" | redact)"; }
info() { _log "${C_BLU}[portfolio]${C_RST} $*"; }
ok()   { _log "${C_GRN}[  ok  ]${C_RST} $*"; }
warn() { _log "${C_YEL}[ warn ]${C_RST} $*"; }
err()  { _log "${C_RED}[error ]${C_RST} $*" >&2; }
hint() { _log "${C_DIM}         $*${C_RST}"; }
die()  { err "$*"; exit 1; }

# ------------------------------------------------------------------ ui -------
hr() { printf '%s\n' "${C_DIM}------------------------------------------------------------${C_RST}"; }

banner() {
  local width=58 line pad BOX_INNER
  BOX_INNER="$(printf '─%.0s' $(seq 1 $width))"
  _box_line() { # _box_line PLAINTEXT COLOR  — pads on the visible length only
    local text="$1" color="$2" pad
    pad=$(( ${#BOX_INNER} - ${#text} ))    # BOX_INNER is the dash string: same visible width
    [ "$pad" -lt 0 ] && pad=0
    printf '%s\n' "${C_CYA}  │${C_RST}${color}${text}${C_RST}$(printf ' %.0s' $(seq 1 $pad))${C_CYA}│${C_RST}"
  }
  printf '%s\n' "${C_CYA}  ┌${BOX_INNER}┐${C_RST}"
  _box_line "  Portfolio CMS - deployment console  v${SCRIPT_VERSION:-dev}" "${C_BLD}"
  _box_line "  Docker + Nginx + SSL + GHCR  |  guided and idempotent" "${C_DIM}"
  printf '%s\n' "${C_CYA}  └${BOX_INNER}┘${C_RST}"
}

pause_key() {   # fallback; lib/menu.sh replaces this with the tty-aware version
  [ "${ASK_YES:-0}" -eq 1 ] && return 0
  local k=""
  ui_read k "${C_DIM}Press Enter to continue (q quits)…${C_RST}" 0 "" || return 0
  [ "$k" = "q" ] && return 200
  return 0
}

# ------------------------------------------------------------ privileges ----
require_root() {
  # CI/test hook: exercises the menu and read-only actions without root. Destructive paths
  # still fail on their own (apt, docker, systemctl) — this only skips the upfront check.
  [ "${PORTFOLIO_ALLOW_UNPRIVILEGED:-0}" = "1" ] && return 0
  if [ "$(id -u)" -ne 0 ]; then
    die "This command needs root. Re-run with sudo:  sudo bash scripts/ubuntu.sh $*"
  fi
}

run_as_root() {
  if [ "$(id -u)" -eq 0 ]; then "$@"; else sudo "$@"; fi
}

# ---------------------------------------------------------------- state -----
write_state() { # write_state KEY VALUE  — install metadata, never secrets
  run_as_root mkdir -p "$(dirname "$STATE_FILE")"
  local k="$1" v="$2" tmp
  tmp="$(mktemp)"
  if [ -f "$STATE_FILE" ]; then
    grep -v "^${k}=" "$STATE_FILE" >"$tmp" 2>/dev/null || : >"$tmp"
  fi
  printf '%s=%s\n' "$k" "$v" >>"$tmp"
  run_as_root cp "$tmp" "$STATE_FILE"; run_as_root chmod 600 "$STATE_FILE"; rm -f "$tmp"
}

read_state() { # read_state KEY [DEFAULT]
  local v=""
  [ -r "$STATE_FILE" ] && v="$(grep -m1 "^$1=" "$STATE_FILE" 2>/dev/null | cut -d= -f2-)"
  printf '%s' "${v:-${2:-}}"
}

is_installed() { [ -d "${INSTALL_DIR:-/opt/portfolio}/.git" ]; }
