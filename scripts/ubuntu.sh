#!/usr/bin/env bash
# portfolio-deploy-version: 0.5.1
# portfolio-deploy — Ubuntu installer / operations console for the Portfolio CMS.
#
# One entry point for everything:
#   sudo bash scripts/ubuntu.sh              interactive console (recommended)
#   sudo bash scripts/ubuntu.sh install      guided install, asks for the token first
#   sudo bash scripts/ubuntu.sh update       pull newest image + code, backup first
#   sudo bash scripts/ubuntu.sh doctor       read-only diagnostics
#   sudo bash scripts/ubuntu.sh status | logs | db | net | token | rollback | containers
#   sudo bash scripts/ubuntu.sh repair-compose
#   sudo bash scripts/ubuntu.sh uninstall
#   bash        scripts/ubuntu.sh selftest   offline unit checks for this script's logic
#   bash        scripts/ubuntu.sh --version | --help
#
# Design rules (learned the hard way, see AGENTS.md §2/§4):
#   1. Never require registry-1.docker.io: it answers 403 to some networks.
#   2. Never decide a deploy path from a curl probe: ask docker, it is authoritative.
#   3. Ask for the GitHub token ONCE, hidden, verify it, store it 0600 outside the repo.
#   4. The installed console is a launcher to this file, so repo updates apply at once.
#   5. Never write the token into a git remote URL, a log line, or argv.

SCRIPT_VERSION="0.5.1"
SCRIPT_NAME="portfolio-deploy"

set -euo pipefail
trap 'remove_askpass_helper 2>/dev/null || true' EXIT

# ------------------------------------------------------------- paths --------
INSTALL_DIR="${PORTFOLIO_DIR:-/opt/portfolio}"
ENV_FILE="$INSTALL_DIR/.env"
COMPOSE_FILE="$INSTALL_DIR/docker-compose.yml"
LOG_FILE="/var/log/portfolio-deploy.log"
CONF_FILE="/etc/portfolio-deploy.conf"
GITHUB_REPO="${GITHUB_REPO:-MASolutionExpert/aiStudio-Myportfolio}"
DEFAULT_BRANCH="main"
ASK_YES=0

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# --------------------------------------------------------------- libs -------
# Sourcing order matters: later modules may reference earlier ones at call time, and a
# module that prints or returns at source time would silently truncate this list.

# shellcheck source=lib/common.sh
. "$here/lib/common.sh"
# shellcheck source=lib/image.sh
. "$here/lib/image.sh"
# shellcheck source=lib/credentials.sh
. "$here/lib/credentials.sh"
# shellcheck source=lib/infra.sh
. "$here/lib/infra.sh"
# shellcheck source=lib/deploy.sh
. "$here/lib/deploy.sh"
# shellcheck source=lib/actions.sh
. "$here/lib/actions.sh"
# shellcheck source=lib/doctor.sh
. "$here/lib/doctor.sh"
# shellcheck source=lib/menu.sh
. "$here/lib/menu.sh"
# shellcheck source=lib/selftest.sh
. "$here/lib/selftest.sh"
run_logged() { # run_logged CMD… — tee output to the log, preserve exit status
  "$@" 2>&1 | tee -a "$LOG_FILE"
  return "${PIPESTATUS[0]}"
}

remove_askpass_helper() { :; }   # placeholder; helpers remove themselves in lib/actions.sh

usage() {
  cat <<USAGE
${SCRIPT_NAME} v${SCRIPT_VERSION} — install, operate and repair the Portfolio CMS on Ubuntu.

Usage:
  sudo bash scripts/ubuntu.sh                     interactive console
  sudo bash scripts/ubuntu.sh install [-y]        guided install (-y = non-interactive)
  sudo bash scripts/ubuntu.sh update [-y]         backup, fetch, pull image, migrate
  sudo bash scripts/ubuntu.sh doctor              read-only diagnostics report
  sudo bash scripts/ubuntu.sh status              containers + endpoints + versions
  sudo bash scripts/ubuntu.sh logs                application / nginx / installer logs
  sudo bash scripts/ubuntu.sh db                  backup, restore, integrity, row counts
  sudo bash scripts/ubuntu.sh net                 domain, TLS, firewall, DNS check
  sudo bash scripts/ubuntu.sh token               inspect / replace / remove stored token
  sudo bash scripts/ubuntu.sh rollback            switch to a previously installed image
  sudo bash scripts/ubuntu.sh containers          start / stop / restart / exec / prune
  sudo bash scripts/ubuntu.sh edit                edit .env and re-apply
  sudo bash scripts/ubuntu.sh repair-compose      fix a broken docker compose only
  sudo bash scripts/ubuntu.sh uninstall           remove the stack (asks twice)
  bash        scripts/ubuntu.sh selftest          offline logic checks (no root, no network)
  bash        scripts/ubuntu.sh --version | --help

The GitHub token is requested inside the flow (hidden input), verified against both the
repository and ghcr.io, then stored in /etc/portfolio/credentials (root:root, 0600).
USAGE
}

setup_log() {
  run_as_root mkdir -p "$(dirname "$LOG_FILE")" 2>/dev/null || true
  if [ ! -e "$LOG_FILE" ]; then run_as_root touch "$LOG_FILE" 2>/dev/null || true; fi
  run_as_root chmod 640 "$LOG_FILE" 2>/dev/null || true
}

main() {
  case "${1:-}" in
    --version|-v) printf '%s v%s\n' "$SCRIPT_NAME" "$SCRIPT_VERSION"; exit 0 ;;
    --help|-h)    usage; exit 0 ;;
    selftest)     selftest_run; exit $? ;;
  esac

  require_root "${1:-menu}"

  local action="menu"
  while [ $# -gt 0 ]; do
    case "$1" in
      install|update|status|doctor|logs|db|net|token|rollback|containers|edit|uninstall|menu|repair-compose)
        action="$1"; shift ;;
      -y|--yes|--non-interactive) ASK_YES=1; shift ;;
      -b|--branch) DEFAULT_BRANCH="${2:?--branch needs a value}"; shift 2 ;;
      --token) GIVEN_GIT_TOKEN="${2:?--token needs a value}"; export GIVEN_GIT_TOKEN; shift 2 ;;
      *) die "Unknown argument: $1 (see --help)" ;;
    esac
  done
  export ASK_YES

  printf "[dbg] post-source menu_run=%s action=%s\n" "$(type -t menu_run || echo NONE)" "${1:-none}" >&2
  setup_log
  banner
  case "$action" in
    menu)           menu_run ;;
    install)        action_install ;;
    update)         action_update ;;
    status)         action_status ;;
    logs)           action_logs ;;
    doctor)         action_doctor ;;
    db)             action_database ;;
    net)            action_network ;;
    token)          action_token ;;
    rollback)       action_rollback ;;
    containers)     action_containers ;;
    edit)           action_edit_env ;;
    uninstall)      action_uninstall ;;
    repair-compose) action_repair_compose ;;
    menu)           menu_run ;;
  esac
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then main "$@"; fi
