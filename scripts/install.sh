#!/usr/bin/env bash
# scripts/install.sh — simple, zero-dependency portfolio installer
#
# Usage:
#   ./scripts/install.sh install [--domain DOMAIN] [--email EMAIL] [--no-tls] [--port PORT] [--build] [--yes]
#   ./scripts/install.sh update [--build] [--yes]
#   ./scripts/install.sh status [--port PORT]
#   ./scripts/install.sh logs [--port PORT] [--since SINCE]
#   ./scripts/install.sh doctor [--port PORT]
#   ./scripts/install.sh uninstall [--yes]
#   ./scripts/install.sh selftest
#   ./scripts/install.sh --version | --help
#
# Everything needed lives inside the repo (docker-compose.yml, .env.example,
# deploy/nginx/portfolio.conf.template, scripts/docker-entrypoint.sh). No
# external script bodies, no ANSI menus, no /dev/fd/9, no one-liner state files.
set -euo pipefail

VERSION="0.5.3"
PROJECT_NAME="aistudio-myportfolio"
INSTALL_DIR="${INSTALL_DIR:-/opt/portfolio}"
DATA_DIR="${DATA_DIR:-/var/lib/portfolio}"
LOG_DIR="${LOG_DIR:-/var/log/portfolio}"
ETC_DIR="${ETC_DIR:-/etc/portfolio}"
NGINX_SITE="${NGINX_SITE:-/etc/nginx/sites-available/portfolio}"
COMPOSE_FILE="${COMPOSE_FILE:-docker-compose.yml}"

say()  { printf '%s\n' "$*"; }
err()  { printf '\033[31m%s\033[0m\n' "$*" >&2 || printf '%s\n' "$*" >&2; }
warn() { printf '\033[33m%s\033[0m\n' "$*" || printf '%s\n' "$*"; }
die()  { err "$*"; exit 1; }

have() { command -v "$1" >/dev/null 2>&1; }

need_root() {
  if [ "${EUID:-$(id -u)}" -ne 0 ]; then
    die "This subcommand requires root. Re-run with sudo."
  fi
}

need_cmd() {
  local missing=0 c
  for c in "$@"; do
    if ! have "$c"; then
      err "missing required command: $c"
      missing=1
    fi
  done
  [ "$missing" -eq 0 ] || die "install prerequisites first (see doctor output)"
}

in_repo() {
  [ -f "$COMPOSE_FILE" ] || die "run this from the repository root (docker-compose.yml not found)"
}

# ---------- subcommands ----------

cmd_version() { say "$VERSION"; }

cmd_help() {
  cat <<EOF
Usage: $0 {install|update|status|logs|doctor|uninstall|selftest} [options]
       $0 {--version|--help}

Subcommands:
  install   Install the portfolio stack (docker compose + nginx optional TLS)
  update    Pull new images and restart the stack
  status    Show container status and exposed ports
  logs      Show recent container logs
  doctor    Check environment prerequisites
  uninstall Remove the stack, data and nginx site
  selftest  Run installer self-checks (this file only)

Options (install):
  --domain DOMAIN   public hostname for nginx (default: localhost)
  --email EMAIL     contact email (used for Let's Encrypt when TLS is on)
  --no-tls          run behind plain HTTP nginx (no certbot)
  --port PORT       host port for the app (default: 3000)
  --build           build images locally instead of pulling from GHCR
  --yes             answer yes to all prompts (non-interactive)

All files needed by the installer ship inside the clone:
  docker-compose.yml, .env.example, deploy/nginx/portfolio.conf.template,
  scripts/docker-entrypoint.sh.
EOF
}

cmd_selftest() {
  local fails=0
  check() { if [ -r "$1" ]; then say "ok: $1"; else err "missing: $1"; fails=$((fails+1)); fi; }
  check docker-compose.yml
  check .env.example
  check deploy/nginx/portfolio.conf.template
  check scripts/docker-entrypoint.sh
  have docker   || { err "missing: docker"; fails=$((fails+1)); }
  have docker-compose || have docker && docker compose version >/dev/null 2>&1 || { err "missing: docker compose"; fails=$((fails+1)); }
  if [ "$fails" -eq 0 ]; then say "selftest: all checks passed"; else say "selftest: $fails check(s) failed"; fi
  return "$fails"
}

cmd_doctor() {
  say "== portfolio doctor =="
  have docker   && say "ok: docker present"   || err "missing: docker"
  have docker-compose || have docker && docker compose version >/dev/null 2>&1 && say "ok: docker compose present" || err "missing: docker compose"
  have nginx    && say "ok: nginx present"     || warn "nginx not installed (only needed for --domain / TLS)"
  have certbot  && say "ok: certbot present"   || warn "certbot not installed (only needed for TLS)"
  have curl     && say "ok: curl present"      || err "missing: curl"
  if [ -f "$COMPOSE_FILE" ]; then say "ok: docker-compose.yml present"; else err "missing: docker-compose.yml"; fi
  say "== done =="
}

cmd_install() {
  local domain="localhost" email="" no_tls=0 port=3000 build=0 yes=0
  while [ $# -gt 0 ]; do
    case "$1" in
      --domain) domain="$2"; shift 2;;
      --email) email="$2"; shift 2;;
      --no-tls) no_tls=1; shift;;
      --port) port="$2"; shift 2;;
      --build) build=1; shift;;
      --yes|-y) yes=1; shift;;
      --*) die "unknown option: $1";;
      *) die "unexpected argument: $1";;
    esac
  done
  need_root
  in_repo
  need_cmd curl
  if [ "$build" -eq 1 ]; then need_cmd docker; need_cmd docker-compose || true; fi

  mkdir -p "$INSTALL_DIR" "$DATA_DIR" "$LOG_DIR" "$ETC_DIR"

  cp -a . "$INSTALL_DIR"/
  cp .env.example "$INSTALL_DIR/.env"
  sed -i "s|^HOST_PORT=.*|HOST_PORT=$port|" "$INSTALL_DIR/.env"
  sed -i "s|^APP_URL=.*|APP_URL=http://$domain:$port|" "$INSTALL_DIR/.env"
  [ -n "$email" ] && sed -i "s|^SSL_EMAIL=.*|SSL_EMAIL=$email|" "$INSTALL_DIR/.env"
  if [ "$no_tls" -eq 1 ]; then sed -i "s|^ENABLE_TLS=.*|ENABLE_TLS=false|" "$INSTALL_DIR/.env"; else sed -i "s|^ENABLE_TLS=.*|ENABLE_TLS=true|" "$INSTALL_DIR/.env"; fi
  if [ "$build" -eq 1 ]; then sed -i "s|^MODE=.*|MODE=build|" "$INSTALL_DIR/.env"; fi

  if [ "$no_tls" -eq 0 ] && [ "$domain" != "localhost" ]; then
    if ! have nginx; then err "nginx required for TLS domain installs"; fi
    if ! have certbot; then err "certbot required for TLS domain installs"; fi
    install -m 0644 deploy/nginx/portfolio.conf.template "$ETC_DIR/portfolio.conf"
    sed -i "s|__DOMAIN__|$domain|g; s|__PORT__|$port|g" "$ETC_DIR/portfolio.conf"
    ln -sf "$ETC_DIR/portfolio.conf" "$NGINX_SITE"
    nginx -t && systemctl reload nginx || true
    certbot --nginx -d "$domain" --email "$email" --agree-tos --non-interactive --redirect || warn "TLS certificate not obtained; stack still runs on HTTP"
  fi

  (cd "$INSTALL_DIR" && if [ "$build" -eq 1 ]; then docker compose build; else docker compose pull; fi && docker compose up -d)
  say "installed: $INSTALL_DIR  (app on :$port)"
}

cmd_update() {
  local build=0 yes=0
  while [ $# -gt 0 ]; do
    case "$1" in
      --build) build=1; shift;;
      --yes|-y) yes=1; shift;;
      *) die "unknown option: $1";;
    esac
  done
  need_root
  [ -d "$INSTALL_DIR" ] || die "nothing installed at $INSTALL_DIR"
  (cd "$INSTALL_DIR" && if [ "$build" -eq 1 ]; then docker compose build; else docker compose pull; fi && docker compose up -d)
  say "updated"
}

cmd_status() {
  local port="${1:-3000}"
  [ -d "$INSTALL_DIR" ] || die "nothing installed at $INSTALL_DIR"
  (cd "$INSTALL_DIR" && docker compose ps)
  say "app port: $port"
}

cmd_logs() {
  local port="${1:-3000}" since=""
  while [ $# -gt 0 ]; do
    case "$1" in
      --port) port="$2"; shift 2;;
      --since) since="$2"; shift 2;;
      *) die "unknown option: $1";;
    esac
  done
  [ -d "$INSTALL_DIR" ] || die "nothing installed at $INSTALL_DIR"
  (cd "$INSTALL_DIR" && docker compose logs --tail=100 ${since:+--since "$since"})
}

cmd_uninstall() {
  local yes=0
  while [ $# -gt 0 ]; do
    case "$1" in
      --yes|-y) yes=1; shift;;
      *) die "unknown option: $1";;
    esac
  done
  need_root
  [ -d "$INSTALL_DIR" ] || die "nothing installed at $INSTALL_DIR"
  if [ "$yes" -eq 0 ]; then
    read -r -p "Remove stack and data at $INSTALL_DIR? [y/N] " ans
    [ "$ans" = "y" ] || [ "$ans" = "Y" ] || die "cancelled"
  fi
  (cd "$INSTALL_DIR" && docker compose down -v || true)
  rm -rf "$INSTALL_DIR" "$DATA_DIR" "$LOG_DIR" "$ETC_DIR/portfolio.conf" "$NGINX_SITE"
  nginx -t 2>/dev/null && systemctl reload nginx || true
  say "uninstalled"
}

# ---------- main ----------

if [ $# -eq 0 ]; then cmd_help; exit 0; fi
case "$1" in
  --version) cmd_version;;
  --help|-h) cmd_help;;
  install) shift; cmd_install "$@";;
  update) shift; cmd_update "$@";;
  status) shift; cmd_status "${1:-3000}";;
  logs) shift; cmd_logs "$@";;
  doctor) cmd_doctor;;
  uninstall) shift; cmd_uninstall "$@";;
  selftest) cmd_selftest;;
  *) die "unknown command: $1 (run --help)";;
esac
