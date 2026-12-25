#!/usr/bin/env bash
# portfolio.sh - the deployment CLI of the Portfolio & Lightweight CMS.
#
# One file. No Docker, no container registry, no npm on the server. It installs
# and operates a systemd service that runs a prebuilt runtime pack published
# by CI as a GitHub Release (application + Node.js runtime + SHA-256 manifest).
#
# The root bootstrap (install.sh) downloads this file and runs it.

set -Eeuo pipefail

REPO="${PORTFOLIO_REPO:-MASolutionExpert/aiStudio-Myportfolio}"
API="https://api.github.com/repos/$REPO"
FEED="https://github.com/$REPO/releases.atom"
DOWNLOAD="${PORTFOLIO_DOWNLOAD:-https://github.com/$REPO/releases/download}"
RAW="https://raw.githubusercontent.com/$REPO"

APP_ROOT="${APP_ROOT:-/opt/portfolio}"
RELEASES_DIR="$APP_ROOT/releases"
CURRENT_LINK="$APP_ROOT/current"
CLI_HOME="$APP_ROOT/bin"
CLI_FILE="$CLI_HOME/portfolio"
PORTFOLIO_BIN_LINK="${PORTFOLIO_BIN_LINK:-/usr/local/bin/portfolio}"

CONF_DIR="${CONF_DIR:-/etc/portfolio}"
ENV_FILE="$CONF_DIR/portfolio.env"

DATA_ROOT="${DATA_ROOT:-/var/lib/portfolio}"
DB_DIR="$DATA_ROOT/data/database"
DB_FILE="$DB_DIR/portfolio.sqlite"
STORAGE_DIR="$DATA_ROOT/data/storage"
BACKUP_DIR="$DATA_ROOT/backups"

SERVICE_NAME="portfolio"
SERVICE_USER="${SERVICE_USER:-portfolio}"
SERVICE_UNIT="${SERVICE_UNIT:-/etc/systemd/system/$SERVICE_NAME.service}"
NGINX_AVAILABLE="${NGINX_AVAILABLE:-/etc/nginx/sites-available/$SERVICE_NAME}"
NGINX_ENABLED="${NGINX_ENABLED:-/etc/nginx/sites-enabled/$SERVICE_NAME}"

PORT="${PORT:-3000}"
HOST_BIND="${HOST_BIND:-127.0.0.1}"
CHANNEL="stable"
CHANNEL_SET=0
EXTRA_ARGS=()
EXTRA_ALLOWED=0
REQUESTED_TAG=""
DOMAIN=""
CERT_EMAIL=""
ADMIN_USER="admin"
ADMIN_EMAIL=""
ADMIN_PASSWORD=""
TLS_MODE="auto"
UNATTENDED=0
HEALTH_TIMEOUT="${HEALTH_TIMEOUT:-180}"

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C_RESET=$'\033[0m'; C_DIM=$'\033[2m'; C_BOLD=$'\033[1m'
  C_RED=$'\033[31m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'; C_CYAN=$'\033[36m'
else
  C_RESET=""; C_DIM=""; C_BOLD=""; C_RED=""; C_GREEN=""; C_YELLOW=""; C_CYAN=""
fi

step(){ printf '\n%s==>%s %s%s%s\n' "$C_CYAN$C_BOLD" "$C_RESET" "$C_BOLD" "$*" "$C_RESET"; }
info(){ printf '       %s%s%s\n' "$C_DIM" "$*" "$C_RESET"; }
ok(){ printf '  %sok%s   %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn(){ printf '  %swarn%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; }
die(){ printf '\n%sERROR%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; exit 1; }

usage(){
  cat <<'HELP'
portfolio - deployment CLI for the Portfolio & Lightweight CMS

Usage:
  portfolio install [flags]       install the service on this server
  portfolio update [flags]        install a newer release (backup, rollback on failure)
  portfolio status                service, version, health and disk usage
  portfolio logs [--follow]       the service journal
  portfolio backup                database + media + configuration backup
  portfolio restore <file>        restore a backup and restart
  portfolio doctor                diagnose a broken installation
  portfolio uninstall [--purge] [--yes]   remove the deployment
  portfolio version               the installed version
  portfolio selftest              self test, without touching the system

Install and update flags:
  --domain=NAME            public domain name (enables TLS)
  --email=ADDRESS          certificate contact address
  --admin-user=NAME        first administrator user name (default admin)
  --admin-email=ADDRESS    first administrator email address
  --admin-password=SECRET  first administrator password
  --port=PORT              local application port (default 3000)
  --channel=candidate|stable    release line to install (default stable)
  --release=TAG            install one exact release tag
  --no-tls                 serve plain HTTP only
  --unattended             never ask a question (uninstall also requires --yes)
  --help                   this text
HELP
}

parse_args(){
  while [ $# -gt 0 ]; do
    case "$1" in
      --domain=*) DOMAIN="${1#*=}" ;;
      --email=*) CERT_EMAIL="${1#*=}" ;;
      --admin-user=*) ADMIN_USER="${1#*=}" ;;
      --admin-email=*) ADMIN_EMAIL="${1#*=}" ;;
      --admin-password=*) ADMIN_PASSWORD="${1#*=}" ;;
      --port=*) PORT="${1#*=}" ;;
      --channel=*) CHANNEL="${1#*=}"; CHANNEL_SET=1 ;;
      --release=*) REQUESTED_TAG="${1#*=}" ;;
      --no-tls) TLS_MODE="no" ;;
      --unattended) UNATTENDED=1 ;;
      --help|-h) usage; exit 0 ;;
      --version) printf 'portfolio 2.0.0\n'; exit 0 ;;
      *)
        if [ "$EXTRA_ALLOWED" -eq 1 ]; then
          EXTRA_ARGS+=("$1")
        else
          die "unknown option: $1 (run portfolio --help)"
        fi
        ;;
    esac
    shift
  done
  case "$CHANNEL" in
    candidate|stable) ;;
    *) die "unknown release channel: $CHANNEL (use candidate or stable)" ;;
  esac
}

require_root(){
  if [ "$(id -u)" -ne 0 ]; then
    die "this command needs root. Run it as: sudo portfolio $*"
  fi
}

need_cmd(){
  command -v "$1" >/dev/null 2>&1 || die "the command '$1' is missing on this server"
}

detect_os(){
  if [ ! -r /etc/os-release ]; then die "cannot read /etc/os-release"; fi
  . /etc/os-release
  case "${ID:-}" in
    debian|ubuntu) ;;
    *) die "${PRETTY_NAME:-this system} is not supported; this installer supports Debian and Ubuntu" ;;
  esac
}

detect_arch(){
  case "$(uname -m)" in
    x86_64|amd64) printf 'linux-x64' ;;
    aarch64|arm64) printf 'linux-arm64' ;;
    *) die "the CPU architecture '$(uname -m)' is not supported (amd64 and arm64 are)" ;;
  esac
}

ensure_packages(){
  local missing=()
  for c in curl tar nginx certbot python3-certbot-nginx sqlite3; do
    if [ "$c" = "python3-certbot-nginx" ]; then
      command -v certbot >/dev/null 2>&1 || missing+=("$c")
    else
      command -v "$c" >/dev/null 2>&1 || missing+=("$c")
    fi
  done
  if [ "${#missing[@]}" -eq 0 ]; then return 0; fi
  step "installing the system packages"
  info "needed: ${missing[*]}"
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq >/dev/null 2>&1 || warn "apt-get update failed; continuing with the current package lists"
  apt-get install -y --no-install-recommends "${missing[@]}" >/dev/null 2>&1 \
    || die "could not install: ${missing[*]}"
  ok "system packages installed"
}

ensure_service_user(){
  if id -u "$SERVICE_USER" >/dev/null 2>&1; then return 0; fi
  useradd --system --home-dir "$DATA_ROOT" --shell /usr/sbin/nologin "$SERVICE_USER" \
    || die "could not create the system user '$SERVICE_USER'"
  ok "system user '$SERVICE_USER' created"
}

ensure_dirs(){
  install -d -m 0755 "$RELEASES_DIR" "$CLI_HOME"
  install -d -m 0750 -o root -g "$SERVICE_USER" "$CONF_DIR"
  install -d -m 0750 -o "$SERVICE_USER" -g "$SERVICE_USER" "$DATA_ROOT" "$DB_DIR" "$STORAGE_DIR"
  install -d -m 0700 -o "$SERVICE_USER" -g "$SERVICE_USER" "$BACKUP_DIR"
}

# --------------------------------------------------------------------------
# release discovery and the runtime pack
# --------------------------------------------------------------------------

parse_candidate_tag_from_feed(){
  # the release feed lists every release, prereleases included
  tr '<' '\n' | grep -o 'releases/tag/[^"]*' | sed 's|.*/||' \
    | grep -E '^v[0-9][0-9.]*-rc\.[0-9]+$' | head -n 1 || true
}

parse_stable_tag_from_json(){
  grep -o '"tag_name": *"[^"]*"' | head -n 1 | sed 's/.*: *"//; s/"$//' || true
}

latest_candidate_tag(){
  local feed json tag
  feed="$(curl -fsS --max-time 30 "$FEED" 2>/dev/null || true)"
  if [ -n "$feed" ]; then
    tag="$(printf '%s' "$feed" | parse_candidate_tag_from_feed || true)"
    if [ -n "$tag" ]; then printf '%s' "$tag"; return 0; fi
  fi
  json="$(curl -fsS --max-time 30 "$API/releases?per_page=20" 2>/dev/null || true)"
  if [ -n "$json" ]; then
    tag="$(printf '%s' "$json" | grep -o '"tag_name": *"[^"]*"' | sed 's/.*"\([^"]*\)"$/\1/' | grep -E -m1 '^v[0-9.]+-rc\.[0-9]+$' || true)"
    if [ -z "$tag" ]; then
      tag="$(printf '%s' "$json" | parse_stable_tag_from_json || true)"
    fi
    if [ -n "$tag" ]; then printf '%s' "$tag"; return 0; fi
  fi
  return 1
}

latest_stable_tag(){
  local json url tag
  json="$(curl -fsS --max-time 30 "$API/releases/latest" 2>/dev/null || true)"
  tag="$(printf '%s' "$json" | parse_stable_tag_from_json || true)"
  if [ -n "$tag" ]; then printf '%s' "$tag"; return 0; fi
  url="$(curl -fsSL --max-time 30 -o /dev/null -w '%{url_effective}' "https://github.com/$REPO/releases/latest" 2>/dev/null || true)"
  tag="${url##*/tag/}"
  if [ -n "$tag" ] && [ "$tag" != "$url" ]; then printf '%s' "$tag"; return 0; fi
  return 1
}

is_valid_release_tag(){
  [[ "$1" =~ ^v[0-9]+\.[0-9]+\.[0-9]+(-rc\.[0-9]+)?$ ]]
}

validate_release_tag(){
  is_valid_release_tag "$1" || die "invalid release tag: $1"
}

resolve_release_tag(){
  local tag=""
  if [ -n "$REQUESTED_TAG" ]; then tag="$REQUESTED_TAG"
  else
    case "$CHANNEL" in
      stable) tag="$(latest_stable_tag)" ;;
      candidate) tag="$(latest_candidate_tag)" ;;
      *) return 1 ;;
    esac
  fi
  [ -n "$tag" ] || return 1
  validate_release_tag "$tag"
  printf '%s' "$tag"
}

pack_asset_name(){
  printf 'portfolio-server-%s-%s.tar.gz' "$1" "$2"
}

download_pack(){
  # download_pack <tag> <arch> <dir> -> prints the path of the verified archive
  local tag="$1" arch="$2" dest="$3" asset file sum
  asset="$(pack_asset_name "$tag" "$arch")"
  file="$dest/$asset"
  mkdir -p "$dest"
  step "downloading the runtime pack" >&2
  info "$asset" >&2
  curl -fL --retry 3 --retry-delay 3 --connect-timeout 20 --max-time 1800 \
    -o "$file" "$DOWNLOAD/$tag/$asset" || die "could not download $asset from the release $tag"
  sum="$file.sha256"
  curl -fL --retry 3 --retry-delay 3 --connect-timeout 20 --max-time 120 \
    -o "$sum" "$DOWNLOAD/$tag/$asset.sha256" || die "could not download the checksum of $asset"
  ( cd "$dest" && sha256sum -c "$asset.sha256" ) >/dev/null 2>&1 \
    || die "the checksum of $asset does not match - the download is broken"
  ok "the SHA-256 of the runtime pack matches the release manifest" >&2
  printf '%s' "$file"
}

extract_pack(){
  # extract_pack <archive> <tag> -> prints the release directory
  local archive="$1" tag="$2" tmp target entry
  validate_release_tag "$tag"
  tmp="$(mktemp -d)"
  target="$RELEASES_DIR/$tag"
  while IFS= read -r entry; do
    case "$entry" in
      /*|../*|*/../*|*/..) rm -rf "$tmp"; die "unsafe path in runtime pack: $entry" ;;
    esac
  done < <(tar -tzf "$archive")
  tar -xzf "$archive" -C "$tmp" || { rm -rf "$tmp"; die "the runtime pack could not be extracted"; }
  if [ ! -f "$tmp/portfolio/VERSION" ]; then
    rm -rf "$tmp"
    die "the runtime pack is incomplete (no VERSION file inside)"
  fi
  rm -rf "$target"
  install -d -m 0755 "$target"
  cp -a "$tmp/portfolio/." "$target/"
  rm -rf "$tmp"
  # a stable release re-ships the candidate bytes, so record the tag that was installed
  printf '%s\n' "$tag" > "$target/VERSION"
  chown -R "$SERVICE_USER:$SERVICE_USER" "$target"
  chmod -R a+rX "$target"
  printf '%s' "$target"
}

installed_version(){
  if [ -f "$CURRENT_LINK/VERSION" ]; then
    head -n 1 "$CURRENT_LINK/VERSION" | tr -d '\r\n'
  fi
}

env_value(){
  [ -r "$ENV_FILE" ] || return 0
  sed -n "s/^$1=//p" "$ENV_FILE" | tail -n 1
}

# --------------------------------------------------------------------------
# the files the installer writes
# --------------------------------------------------------------------------

render_env_file(){
  # render_env_file <session-secret> <admin-password>
  local secret="$1" password="$2" app_url
  if [ -n "$DOMAIN" ]; then
    if [ "$TLS_MODE" = "no" ]; then app_url="http://$DOMAIN"; else app_url="https://$DOMAIN"; fi
  else
    app_url="http://127.0.0.1:$PORT"
  fi
  cat <<ENV
# Managed by portfolio.sh - do not edit by hand.
# Every value here ends up in the service environment. Keep the file readable
# by root and the service user only.
NODE_ENV=production
PORT=$PORT
HOST=$HOST_BIND
APP_URL=$app_url
DOMAIN=$DOMAIN
DATABASE_URL=file:$DB_FILE
STORAGE_ROOT=$STORAGE_DIR
SESSION_SECRET=$secret
ADMIN_BOOTSTRAP_USERNAME=$ADMIN_USER
ADMIN_BOOTSTRAP_EMAIL=$ADMIN_EMAIL
ADMIN_BOOTSTRAP_PASSWORD="$password"
AUTO_SEED=true
CACHE_TTL=300
UPLOAD_MAX_SIZE=26214400
ENV
}

render_systemd_unit(){
  cat <<UNIT
# Managed by portfolio.sh - do not edit by hand.
[Unit]
Description=Portfolio & Lightweight CMS
Documentation=https://github.com/$REPO
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=$SERVICE_USER
Group=$SERVICE_USER
WorkingDirectory=$CURRENT_LINK/app
EnvironmentFile=$ENV_FILE
ExecStart=$CURRENT_LINK/bin/portfolio-start.sh
Restart=always
RestartSec=5
TimeoutStopSec=30
KillSignal=SIGTERM
StandardOutput=journal
StandardError=journal
SyslogIdentifier=portfolio

# hardening: the service may only write into the data directory
NoNewPrivileges=true
PrivateTmp=true
ProtectHome=true
ProtectSystem=full
ProtectKernelTunables=true
ProtectKernelModules=true
ProtectControlGroups=true
RestrictSUIDSGID=true
LockPersonality=true
ReadWritePaths=$DATA_ROOT

[Install]
WantedBy=multi-user.target
UNIT
}

# Published at https://www.cloudflare.com/ips/ (last changed 2023-09-28).
CLOUDFLARE_RANGES="103.21.244.0/22 103.22.200.0/22 103.31.4.0/22 104.16.0.0/13 104.24.0.0/14 108.162.192.0/18 131.0.72.0/22 141.101.64.0/18 162.158.0.0/15 172.64.0.0/13 173.245.48.0/20 188.114.96.0/20 190.93.240.0/20 197.234.240.0/22 198.41.128.0/17 2400:cb00::/32 2606:4700::/32 2803:f800::/32 2405:b500::/32 2405:8100::/32 2a06:98c0::/29 2c0f:f248::/32"

cloudflare_realip(){
  # Behind the Cloudflare proxy, take the visitor address from CF-Connecting-IP.
  # nginx believes that header only when the connection comes from these ranges,
  # so it changes nothing for a site that does not use Cloudflare.
  local range
  for range in $CLOUDFLARE_RANGES; do printf '    set_real_ip_from %s;\n' "$range"; done
  printf '    real_ip_header CF-Connecting-IP;\n'
}

render_nginx_site(){
  # render_nginx_site <http|tls>
  if [ "${1:-http}" = "tls" ]; then
    cat <<'NGINX'
# Managed by portfolio.sh - do not edit by hand.
server {
    listen 80;
    listen [::]:80;
    server_name __DOMAIN__;

    location ^~ /.well-known/acme-challenge/ {
        root /var/www/html;
        default_type "text/plain";
    }

    location / {
        return 301 https://__DOMAIN__$request_uri;
    }
}

server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name __DOMAIN__;

    ssl_certificate     /etc/letsencrypt/live/__DOMAIN__/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/__DOMAIN__/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_session_cache shared:SSL:10m;
    ssl_session_timeout 1d;

    client_max_body_size 26m;

__REALIP__

    gzip on;
    gzip_comp_level 5;
    gzip_min_length 512;
    gzip_vary on;
    gzip_proxied any;
    gzip_types text/plain text/css application/javascript application/json application/xml image/svg+xml;

    # hashed build assets: served by nginx from disk and cached for a year
    location /_next/static/ {
        alias __CURRENT__/app/.next/static/;
        access_log off;
        add_header Cache-Control "public, max-age=31536000, immutable";
        add_header X-Content-Type-Options "nosniff";
    }

    location / {
        proxy_pass http://127.0.0.1:__PORT__;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Host $host;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection $http_connection;
        proxy_read_timeout 60s;
    }
}
NGINX
  else
    cat <<'NGINX'
# Managed by portfolio.sh - do not edit by hand.
server {
    listen 80;
    listen [::]:80;
    server_name __DOMAIN__;

    client_max_body_size 26m;

__REALIP__

    location ^~ /.well-known/acme-challenge/ {
        root /var/www/html;
        default_type "text/plain";
    }

    gzip on;
    gzip_comp_level 5;
    gzip_min_length 512;
    gzip_vary on;
    gzip_proxied any;
    gzip_types text/plain text/css application/javascript application/json application/xml image/svg+xml;

    # hashed build assets: served by nginx from disk and cached for a year
    location /_next/static/ {
        alias __CURRENT__/app/.next/static/;
        access_log off;
        add_header Cache-Control "public, max-age=31536000, immutable";
        add_header X-Content-Type-Options "nosniff";
    }

    location / {
        proxy_pass http://127.0.0.1:__PORT__;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Host $host;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection $http_connection;
        proxy_read_timeout 60s;
    }
}
NGINX
  fi
}

write_nginx_site(){
  # write_nginx_site <http|tls>
  local mode="${1:-http}" target="$NGINX_AVAILABLE"
  mkdir -p "$(dirname "$target")" "$(dirname "$NGINX_ENABLED")"
  render_nginx_site "$mode" | awk -v realip="$(cloudflare_realip)" '$0 == "__REALIP__" { print realip; next } { print }' | sed -e "s|__DOMAIN__|$DOMAIN|g" -e "s|__PORT__|$PORT|g" -e "s|__CURRENT__|$CURRENT_LINK|g" > "$target"
  chmod 0644 "$target"
  ln -sfn "$target" "$NGINX_ENABLED"
  nginx -t >/dev/null 2>&1 || die "the generated nginx configuration is invalid"
}

# --------------------------------------------------------------------------
# the service lifecycle
# --------------------------------------------------------------------------

random_password(){
  head -c 24 /dev/urandom | base64 | tr -d '=+/' | cut -c1-20
}

random_secret(){
  head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n'
}

ask(){
  # ask <prompt> <default>
  local prompt="$1" default="${2:-}" answer=""
  if [ "$UNATTENDED" -eq 1 ]; then printf '%s' "$default"; return 0; fi
  if [ -r /dev/tty ]; then
    read -r -p "$prompt" answer < /dev/tty || answer=""
  else
    read -r -p "$prompt" answer || answer=""
  fi
  [ -n "$answer" ] || answer="$default"
  printf '%s' "$answer"
}

ask_secret(){
  local prompt="$1" answer=""
  if [ "$UNATTENDED" -eq 1 ]; then printf ''; return 0; fi
  if [ -r /dev/tty ]; then
    read -r -s -p "$prompt" answer < /dev/tty || answer=""
  else
    read -r -s -p "$prompt" answer || answer=""
  fi
  printf '\n' >/dev/tty 2>/dev/null || true
  printf '%s' "$answer"
}

configured_port(){
  # The installed CLI may run with its default PORT, while the service uses
  # the port persisted by the installer. Read only the numeric PORT setting;
  # do not source the secret-bearing environment file into the CLI process.
  local configured=""
  if [ -r "$ENV_FILE" ]; then
    configured="$(awk -F= '/^PORT=[0-9]+$/ { value=$2 } END { print value }' "$ENV_FILE")"
  fi
  if [[ "$configured" =~ ^[0-9]{1,5}$ ]] && [ "$configured" -ge 1 ] && [ "$configured" -le 65535 ]; then
    printf '%s' "$configured"
  else
    printf '%s' "$PORT"
  fi
}

wait_for_health(){
  local port url deadline
  port="$(configured_port)"
  url="http://127.0.0.1:$port/api/readyz"
  deadline=$((SECONDS + ${1:-120}))
  while [ "$SECONDS" -lt "$deadline" ]; do
    if curl -fsS --max-time 5 "$url" >/dev/null 2>&1; then return 0; fi
    sleep 2
  done
  warn "readiness probe timed out at $url"
  service_journal 80
  return 1
}

service_journal(){
  journalctl -u "$SERVICE_NAME" -n "${1:-40}" --no-pager >&2 || true
}

create_backup(){
  # Creates a complete, verified archive. Any source-copy error aborts the backup.
  local stamp tmp archive base
  [ -f "$DB_FILE" ] && [ -f "$ENV_FILE" ] && [ -d "$STORAGE_DIR" ] || return 1
  command -v sqlite3 >/dev/null 2>&1 || return 1
  install -d -m 0700 "$BACKUP_DIR"
  stamp="$(date -u +%Y%m%dT%H%M%SZ)"
  tmp="$(mktemp -d "$BACKUP_DIR/.backup.XXXXXX")" || return 1
  archive="$BACKUP_DIR/portfolio-backup-$stamp.tar.gz"
  base="$(basename "$archive")"
  if ! mkdir -p "$tmp/payload/database" "$tmp/payload/storage" "$tmp/payload/config" ||
     ! sqlite3 "$DB_FILE" ".backup '$tmp/payload/database/portfolio.sqlite'" >/dev/null 2>&1 ||
     ! sqlite3 "$tmp/payload/database/portfolio.sqlite" 'PRAGMA integrity_check;' 2>/dev/null | grep -qx 'ok' ||
     ! cp -a "$STORAGE_DIR/." "$tmp/payload/storage/" ||
     ! cp -a "$ENV_FILE" "$tmp/payload/config/portfolio.env" ||
     ! tar -czf "$tmp/$base" -C "$tmp" payload ||
     ! tar -tzf "$tmp/$base" >/dev/null; then
    rm -rf "$tmp"; return 1
  fi
  if ! (cd "$tmp" && sha256sum "$base" > "$base.sha256") ||
     ! mv "$tmp/$base" "$archive" ||
     ! mv "$tmp/$base.sha256" "$archive.sha256"; then
    rm -f "$archive" "$archive.sha256"; rm -rf "$tmp"; return 1
  fi
  chmod 0600 "$archive" "$archive.sha256"
  rm -rf "$tmp"
  printf '%s' "$archive"
}

restore_backup(){
  # restore_backup <archive>; validate and stage before stopping the service.
  local archive="$1" tmp base db_stage env_stage storage_stage old_db old_env old_storage
  [ -f "$archive" ] || die "the backup '$archive' does not exist"
  [ -f "$archive.sha256" ] || die "the backup checksum file is missing"
  base="$(basename "$archive")"
  (cd "$(dirname "$archive")" && sha256sum -c "$base.sha256" >/dev/null 2>&1) ||
    die "the checksum of the backup does not match"
  command -v sqlite3 >/dev/null 2>&1 || die "sqlite3 is required to validate a restore"
  tmp="$(mktemp -d "$DATA_ROOT/.restore.XXXXXX")" || die "could not create restore staging directory"
  local entry
  while IFS= read -r entry; do
    case "$entry" in
      /*|../*|*/../*|*/..) rm -rf "$tmp"; die "unsafe path in backup archive: $entry" ;;
    esac
  done < <(tar -tzf "$archive")
  if ! tar -xzf "$archive" -C "$tmp" ||
     [ ! -f "$tmp/payload/database/portfolio.sqlite" ] ||
     [ ! -f "$tmp/payload/config/portfolio.env" ] ||
     [ ! -d "$tmp/payload/storage" ] ||
     ! sqlite3 "$tmp/payload/database/portfolio.sqlite" 'PRAGMA integrity_check;' 2>/dev/null | grep -qx 'ok'; then
    rm -rf "$tmp"; die "the backup is incomplete, invalid, or contains a corrupt database"
  fi
  db_stage="$tmp/portfolio.sqlite"
  env_stage="$tmp/portfolio.env"
  storage_stage="$tmp/storage"
  old_db="$tmp/database-before-restore"
  old_env="$tmp/config-before-restore"
  old_storage="$tmp/storage-before-restore"
  if ! cp -a "$tmp/payload/database/portfolio.sqlite" "$db_stage" ||
     ! cp -a "$tmp/payload/config/portfolio.env" "$env_stage" ||
     ! cp -a "$tmp/payload/storage" "$storage_stage"; then
    rm -rf "$tmp"; die "could not stage restore data"
  fi
  # Snapshot the current state so a failed restart can be reverted.
  if [ -f "$DB_FILE" ] && ! sqlite3 "$DB_FILE" ".backup '$old_db'" >/dev/null 2>&1; then
    rm -rf "$tmp"; die "could not protect the current database; restore cancelled"
  fi
  if [ -f "$ENV_FILE" ] && ! cp -a "$ENV_FILE" "$old_env"; then
    rm -rf "$tmp"; die "could not protect the current configuration; restore cancelled"
  fi
  if [ -d "$STORAGE_DIR" ] && ! cp -a "$STORAGE_DIR" "$old_storage"; then
    rm -rf "$tmp"; die "could not protect the current storage; restore cancelled"
  fi
  chown "$SERVICE_USER:$SERVICE_USER" "$db_stage"
  chmod 0640 "$env_stage"
  chown "root:$SERVICE_USER" "$env_stage"
  systemctl stop "$SERVICE_NAME" || { rm -rf "$tmp"; die "could not stop the service safely"; }
  mkdir -p "$DB_DIR" "$CONF_DIR"
  rm -f "$DB_FILE-wal" "$DB_FILE-shm"
  if ! mv "$db_stage" "$DB_FILE" ||
     ! mv "$env_stage" "$ENV_FILE"; then
    warn "restore file replacement failed; restoring the previous state"
    [ -f "$old_db" ] && cp -f "$old_db" "$DB_FILE"
    [ -f "$old_env" ] && cp -f "$old_env" "$ENV_FILE"
    systemctl start "$SERVICE_NAME" >/dev/null 2>&1 || true
    rm -rf "$tmp"
    return 1
  fi
  rm -rf "$STORAGE_DIR"
  if ! mv "$storage_stage" "$STORAGE_DIR"; then
    warn "storage replacement failed; restoring the previous state"
    [ -f "$old_db" ] && cp -f "$old_db" "$DB_FILE"
    [ -f "$old_env" ] && cp -f "$old_env" "$ENV_FILE"
    rm -rf "$STORAGE_DIR"
    [ -d "$old_storage" ] && cp -a "$old_storage" "$STORAGE_DIR"
    systemctl start "$SERVICE_NAME" >/dev/null 2>&1 || true
    rm -rf "$tmp"
    return 1
  fi
  chown -R "$SERVICE_USER:$SERVICE_USER" "$STORAGE_DIR"
  chown "$SERVICE_USER:$SERVICE_USER" "$DB_FILE"
  if systemctl start "$SERVICE_NAME" && wait_for_health "$HEALTH_TIMEOUT"; then
    rm -rf "$tmp"
    return 0
  fi
  warn "restored data did not pass readiness; reverting to the pre-restore state"
  systemctl stop "$SERVICE_NAME" >/dev/null 2>&1 || true
  rm -f "$DB_FILE-wal" "$DB_FILE-shm"
  [ -f "$old_db" ] && cp -f "$old_db" "$DB_FILE"
  [ -f "$old_env" ] && cp -f "$old_env" "$ENV_FILE"
  rm -rf "$STORAGE_DIR"
  [ -d "$old_storage" ] && cp -a "$old_storage" "$STORAGE_DIR"
  chown -R "$SERVICE_USER:$SERVICE_USER" "$STORAGE_DIR" 2>/dev/null || true
  chown "$SERVICE_USER:$SERVICE_USER" "$DB_FILE" 2>/dev/null || true
  systemctl start "$SERVICE_NAME" >/dev/null 2>&1 || true
  rm -rf "$tmp"
  return 1
}

prune_releases(){
  local keep="${1:-2}" dirs=() d i
  while IFS= read -r d; do dirs+=("$d"); done < <(find "$RELEASES_DIR" -mindepth 1 -maxdepth 1 -type d -printf '%T@ %p\n' 2>/dev/null | sort -rn | cut -d' ' -f2-)
  for (( i=keep; i<${#dirs[@]}; i++ )); do
    rm -rf "${dirs[$i]}"
    info "removed the old release $(basename "${dirs[$i]}")"
  done
}

check_dns(){
  getent ahosts "$DOMAIN" >/dev/null 2>&1 \
    || die "the domain '$DOMAIN' does not resolve. Point its DNS record to this server first."
}

open_web_ports(){
  # Only adds allow rules to an already active ufw. It never enables a firewall
  # and never touches SSH, so it cannot lock the operator out.
  command -v ufw >/dev/null 2>&1 || return 0
  ufw status 2>/dev/null | grep -q '^Status: active' || return 0
  if ufw allow 80/tcp >/dev/null && ufw allow 443/tcp >/dev/null; then
    ok "ports 80 and 443 are allowed in ufw"
  else
    warn "could not open ports 80/443 in ufw"
  fi
}

clear_bootstrap_password(){
  # the admin exists in the database once the service is ready
  sed -i 's/^ADMIN_BOOTSTRAP_PASSWORD=.*/ADMIN_BOOTSTRAP_PASSWORD=/' "$ENV_FILE"
}

wait_for_proxy(){
  # "systemctl reload" returns before nginx serves the new site
  local i
  for i in $(seq 1 20); do
    curl -fs -o /dev/null --max-time 3 -H "Host: $DOMAIN" http://127.0.0.1/api/healthz && return 0
    sleep 1
  done
  warn "nginx does not answer for $DOMAIN yet - check: nginx -T and portfolio doctor"
}

cmd_apply_config(){
  # Rewrite the unit and the nginx site, so server settings ship with a release.
  require_root
  DOMAIN="$(env_value DOMAIN)"
  PORT="$(configured_port)"
  render_systemd_unit > "$SERVICE_UNIT"
  systemctl daemon-reload
  [ -n "$DOMAIN" ] && command -v nginx >/dev/null 2>&1 || return 0
  local mode=http previous=""
  [ -f "/etc/letsencrypt/live/$DOMAIN/fullchain.pem" ] && mode=tls
  if [ -f "$NGINX_AVAILABLE" ]; then previous="$(mktemp)"; cp "$NGINX_AVAILABLE" "$previous"; fi
  if (write_nginx_site "$mode"); then
    systemctl reload nginx || warn "could not reload nginx"
    ok "server configuration is up to date"
  elif [ -n "$previous" ]; then
    cp "$previous" "$NGINX_AVAILABLE"
    warn "the new nginx configuration was rejected; the previous one is kept"
  fi
  [ -z "$previous" ] || rm -f "$previous"
}

cmd_install(){
  require_root
  detect_os
  local arch tag work archive target secret generated=""
  arch="$(detect_arch)"
  step "portfolio installation"
  info "system: ${PRETTY_NAME:-unknown}"
  info "architecture: $arch"
  if [ -e "$CURRENT_LINK" ]; then
    info "already installed ($(installed_version)) - updating instead"
    cmd_update
    return
  fi
  # A kept configuration (after uninstall or a failed install) is reused as is.
  local reuse=0
  if [ -f "$ENV_FILE" ]; then
    reuse=1
    DOMAIN="$(env_value DOMAIN)"
    PORT="$(configured_port)"
    case "$(env_value APP_URL)" in http://*) TLS_MODE="no" ;; esac
    info "reusing the kept configuration and data"
  fi
  ensure_packages
  if ! command -v nginx >/dev/null 2>&1; then
    warn "nginx is not available; the application will listen on 0.0.0.0:$PORT without TLS"
    HOST_BIND="0.0.0.0"
  fi
  ensure_service_user
  ensure_dirs
  if [ "$reuse" -eq 0 ]; then
  if [ -z "$DOMAIN" ]; then DOMAIN="$(ask 'Public domain name (empty = local only): ' '')"; fi
  if [ -n "$DOMAIN" ] && [ "$TLS_MODE" != "no" ]; then
    if [ -z "$CERT_EMAIL" ]; then CERT_EMAIL="$(ask 'Certificate contact email: ' '')"; fi
    [ -n "$CERT_EMAIL" ] || die "a certificate contact email is required (--email=ADDRESS)"
  fi
  if [ -z "$ADMIN_USER" ]; then ADMIN_USER="$(ask 'Administrator user name [admin]: ' 'admin')"; fi
  if [ -z "$ADMIN_EMAIL" ]; then ADMIN_EMAIL="$(ask 'Administrator email: ' '')"; fi
  [[ "$ADMIN_EMAIL" =~ ^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$ ]] \
    || die "a valid administrator email is required (--admin-email=ADDRESS)"
  [[ "$ADMIN_USER" =~ ^[A-Za-z0-9._-]{3,60}$ ]] \
    || die "the administrator user name needs 3-60 letters, digits, dots, underscores or hyphens"
  if [ -n "$DOMAIN" ]; then
    [[ "$DOMAIN" =~ ^[A-Za-z0-9.-]+$ ]] || die "invalid domain name: $DOMAIN"
    check_dns
  fi
  if [ -z "$ADMIN_PASSWORD" ]; then
    ADMIN_PASSWORD="$(ask_secret 'Administrator password, 8+ characters (empty = generated): ')"
    if [ -z "$ADMIN_PASSWORD" ]; then ADMIN_PASSWORD="$(random_password)"; generated="yes"; fi
  fi
  [ "${#ADMIN_PASSWORD}" -ge 8 ] && [ "${#ADMIN_PASSWORD}" -le 128 ] \
    || die "the administrator password needs 8 to 128 characters"
  case "$ADMIN_PASSWORD" in
    *\"*|*\\*|*$'\n'*) die "the administrator password must not contain a double quote, a backslash or a newline" ;;
  esac
  elif [ -n "$DOMAIN" ] && [ "$TLS_MODE" != "no" ] && [ -z "$CERT_EMAIL" ]; then
    CERT_EMAIL="$(ask 'Certificate contact email: ' '')"
  fi
  tag="$(resolve_release_tag || true)"
  [ -n "$tag" ] || die "no release could be resolved - check that this server can reach github.com"
  info "release: $tag"
  work="$(mktemp -d)"
  archive="$(download_pack "$tag" "$arch" "$work")"
  target="$(extract_pack "$archive" "$tag")"
  rm -rf "$work"
  ok "the runtime pack is unpacked in $target"
  if [ "$reuse" -eq 0 ]; then
  secret="$(random_secret)"
  render_env_file "$secret" "$ADMIN_PASSWORD" > "$ENV_FILE.new"
  chmod 0640 "$ENV_FILE.new"
  chown "root:$SERVICE_USER" "$ENV_FILE.new"
  mv -f "$ENV_FILE.new" "$ENV_FILE"
  ok "the configuration is written to $ENV_FILE"
  fi
  render_systemd_unit > "$SERVICE_UNIT"
  chmod 0644 "$SERVICE_UNIT"
  systemctl daemon-reload
  systemctl enable "$SERVICE_NAME" >/dev/null 2>&1 || true
  ln -sfnT "$target" "$CURRENT_LINK"
  step "starting the service"
  if ! systemctl restart "$SERVICE_NAME"; then
    service_journal 40
    die "the service could not be started"
  fi
  if ! wait_for_health "$HEALTH_TIMEOUT"; then
    service_journal 40
    die "the application did not become ready - see the journal above"
  fi
  ok "the application is healthy on 127.0.0.1:$PORT"
  [ "$reuse" -eq 1 ] || clear_bootstrap_password
  if [ -n "$DOMAIN" ] && command -v nginx >/dev/null 2>&1; then
    step "configuring nginx for $DOMAIN"
    open_web_ports
    write_nginx_site http
    systemctl enable nginx >/dev/null 2>&1 || true
    systemctl reload nginx >/dev/null 2>&1 || systemctl restart nginx
    if [ "$TLS_MODE" != "no" ]; then
      info "requesting a certificate for $DOMAIN"
      if certbot --nginx -d "$DOMAIN" -m "$CERT_EMAIL" --non-interactive --agree-tos --redirect >/dev/null 2>&1; then
        write_nginx_site tls
        systemctl reload nginx >/dev/null 2>&1 || systemctl restart nginx
        ok "the TLS certificate is installed for $DOMAIN"
      else
        die "TLS certificate issuance failed. The installation is incomplete; the site must not be treated as HTTPS-ready. Check DNS and ports 80/443, then retry certbot."
      fi
    fi
    wait_for_proxy
  elif [ -n "$DOMAIN" ]; then
    warn "nginx is not available; the application is reachable on port $PORT only"
  fi
  if [ -f "$0" ]; then install -m 0755 "$0" "$CLI_FILE" 2>/dev/null || true; fi
  ln -sfn "$CLI_FILE" "$PORTFOLIO_BIN_LINK" 2>/dev/null || true
  step "the installation is complete"
  if [ -n "$DOMAIN" ]; then
    if [ "$TLS_MODE" = "no" ]; then printf '  URL        : http://%s\n' "$DOMAIN"; else printf '  URL        : https://%s\n' "$DOMAIN"; fi
  else
    printf '  URL        : http://127.0.0.1:%s\n' "$PORT"
  fi
  printf '  version    : %s\n' "$tag"
  [ "$reuse" -eq 1 ] || printf '  administrator : %s <%s>\n' "$ADMIN_USER" "$ADMIN_EMAIL"
  if [ -n "$generated" ]; then printf '  password  : %s\n' "$ADMIN_PASSWORD"; fi
  printf '  data      : %s\n' "$DATA_ROOT"
  printf '  config    : %s\n' "$ENV_FILE"
  printf '  logs      : journalctl -u %s -f\n' "$SERVICE_NAME"
}

cmd_update(){
  require_root
  detect_os
  local arch tag current work archive target backup
  current="$(installed_version)"
  [ -n "$current" ] || die "there is no installation on this server"
  arch="$(detect_arch)"
  # a server running a test candidate keeps receiving candidates
  if [ "$CHANNEL_SET" -eq 0 ]; then
    case "$current" in *-rc.*) CHANNEL="candidate" ;; esac
  fi
  tag="$(resolve_release_tag || true)"
  [ -n "$tag" ] || die "no release could be resolved - check that this server can reach github.com"
  if [ "$tag" = "$current" ]; then
    ok "the server already runs $current"
    cmd_apply_config
    return 0
  fi
  step "updating $current to $tag"
  backup="$(create_backup || true)"
  [ -n "$backup" ] || die "the backup failed - the update was cancelled to protect the data"
  ok "a verified backup was created: $backup"
  work="$(mktemp -d)"
  archive="$(download_pack "$tag" "$arch" "$work")"
  target="$(extract_pack "$archive" "$tag")"
  rm -rf "$work"
  systemctl stop "$SERVICE_NAME" >/dev/null 2>&1 || true
  ln -sfnT "$target" "$CURRENT_LINK"
  if systemctl start "$SERVICE_NAME" && wait_for_health "$HEALTH_TIMEOUT"; then
    ok "the service now runs $tag"
    if [ -f "$target/app/scripts/portfolio.sh" ]; then
      install -m 0755 "$target/app/scripts/portfolio.sh" "$CLI_FILE" || warn "could not refresh the portfolio command"
      "$CLI_FILE" apply-config || warn "could not apply the server configuration"
    fi
    prune_releases 2
  else
    warn "the new release did not become healthy - rolling back to $current"
    systemctl stop "$SERVICE_NAME" >/dev/null 2>&1 || true
    ln -sfnT "$RELEASES_DIR/$current" "$CURRENT_LINK"
    restore_backup "$backup" || warn "the automatic restore failed - use: portfolio restore $backup"
    systemctl start "$SERVICE_NAME" >/dev/null 2>&1 || true
    die "the update failed and was rolled back to $current"
  fi
}

# --------------------------------------------------------------------------
# operations
# --------------------------------------------------------------------------

cmd_status(){
  local version state health
  version="$(installed_version)"
  step "status"
  if [ -n "$version" ]; then
    printf '  version        : %s\n' "$version"
    printf '  release        : %s\n' "$CURRENT_LINK"
  else
    printf '  version        : not installed\n'
  fi
  if command -v systemctl >/dev/null 2>&1; then
    state="$(systemctl is-active "$SERVICE_NAME" 2>/dev/null || true)"
    printf '  service        : %s\n' "${state:-unknown}"
  fi
  health="$(curl -fsS --max-time 5 "http://127.0.0.1:$(configured_port)/api/readyz" 2>/dev/null || true)"
  if [ -n "$health" ]; then
    printf '  readiness      : %s\n' "$(printf '%s' "$health" | tr -d '\n' | cut -c1-160)"
  else
    printf '  readiness      : unreachable\n'
  fi
  if [ -d "$DATA_ROOT" ]; then
    printf '  data           : %s (%s)\n' "$DATA_ROOT" "$(du -sh "$DATA_ROOT" 2>/dev/null | cut -f1)"
  fi
  if [ -f "$ENV_FILE" ]; then
    printf '  configuration  : %s\n' "$ENV_FILE"
  fi
}

cmd_logs(){
  local follow=""
  for a in "${EXTRA_ARGS[@]:-}"; do
    [ -n "$a" ] || continue
    case "$a" in
      --follow|-f) follow="-f" ;;
      *) die "unknown option for logs: $a" ;;
    esac
  done
  journalctl -u "$SERVICE_NAME" $follow --no-pager
}

cmd_backup(){
  require_root
  step "creating a backup"
  local archive
  archive="$(create_backup || true)"
  [ -n "$archive" ] || die "the backup failed"
  ok "backup: $archive"
  ok "checksum: $archive.sha256"
  info "restore it with: portfolio restore $archive"
}

cmd_restore(){
  require_root
  local archive="${EXTRA_ARGS[0]:-}" pre_backup
  [ -n "$archive" ] || die "usage: portfolio restore <backup-file>"
  [ -f "$archive" ] || archive="$BACKUP_DIR/$archive"
  [ -f "$archive" ] || die "the backup '$archive' does not exist"
  step "validating restore and protecting the current installation"
  pre_backup="$(create_backup || true)"
  [ -n "$pre_backup" ] || die "could not create a pre-restore backup; restore was cancelled"
  ok "pre-restore backup: $pre_backup"
  step "restoring $archive"
  restore_backup "$archive" || die "the service did not become healthy after the restore; inspect the retained backup and service journal"
  ok "the backup was restored and the service is healthy"
}

cmd_doctor(){
  local failed=0 domain=""
  check(){
    if eval "$2" >/dev/null 2>&1; then printf '  ok   %s\n' "$1";
    else printf '  FAIL %s\n' "$1"; failed=$((failed+1)); fi
  }
  step "diagnostics"
  check "the operating system is supported" "grep -Eq '^(ID=)?\"?(debian|ubuntu)\"?' /etc/os-release"
  check "the CPU architecture is supported" "uname -m | grep -Eq '^(x86_64|amd64|aarch64|arm64)$'"
  check "curl is installed" "command -v curl"
  check "tar is installed" "command -v tar"
  check "sha256sum is installed" "command -v sha256sum"
  check "the service unit exists" "[ -f $SERVICE_UNIT ]"
  check "the service is enabled" "systemctl is-enabled $SERVICE_NAME"
  check "the service is running" "systemctl is-active $SERVICE_NAME"
  check "the current release is complete" "[ -f $CURRENT_LINK/VERSION ] && [ -x $CURRENT_LINK/bin/portfolio-start.sh ]"
  check "the configuration file exists" "[ -f $ENV_FILE ]"
  check "the configuration file is not world readable" "[ \$(stat -c %a $ENV_FILE 2>/dev/null || echo 999) != 644 ]"
  check "the database file exists" "[ -f $DB_FILE ]"
  check "the database passes the integrity check" "command -v sqlite3 >/dev/null 2>&1 && sqlite3 $DB_FILE 'PRAGMA integrity_check;' | grep -q '^ok$'"
  check "the storage directory is writable" "[ -d $STORAGE_DIR ] && [ -w $STORAGE_DIR ]"
  doctor_port="$(configured_port)"
  check "the readiness endpoint answers" "curl -fsS --max-time 5 http://127.0.0.1:$doctor_port/api/readyz"
  if command -v nginx >/dev/null 2>&1; then
    check "the nginx configuration is valid" "nginx -t"
    check "the nginx site is enabled" "[ -e $NGINX_ENABLED ]"
  fi
  domain="$(grep -E '^DOMAIN=' "$ENV_FILE" 2>/dev/null | cut -d= -f2- || true)"
  if [ -n "$domain" ] && [ -d "/etc/letsencrypt/live/$domain" ]; then
    check "the certificate is valid" "openssl x509 -enddate -noout -in /etc/letsencrypt/live/$domain/fullchain.pem | grep -q 'notAfter'"
  fi
  check "there is free disk space" "df -Pk / | awk 'NR==2 {exit (\$4 > 512000 ? 0 : 1)}'"
  printf '\n'
  if [ "$failed" -eq 0 ]; then
    ok "everything looks healthy"
    return 0
  fi
  warn "$failed checks failed"
  return 1
}

cmd_uninstall(){
  require_root
  local purge=0 a
  for a in "${EXTRA_ARGS[@]:-}"; do
    [ -n "$a" ] || continue
    case "$a" in
      --purge) purge=1 ;;
      --yes) ;;
      *) die "unknown option for uninstall: $a" ;;
    esac
  done
  if [ "$UNATTENDED" -eq 1 ] && [ "${EXTRA_ARGS[*]:-}" != *"--yes"* ]; then
    die "unattended uninstall requires --yes"
  fi
  if [[ " ${EXTRA_ARGS[*]:-} " != *" --yes "* ]]; then
    local answer=""
    read -r -p "Remove the Portfolio deployment? Data and secrets will be preserved unless --purge is used. [y/N] " answer < /dev/tty || answer=""
    [ "$answer" = "y" ] || [ "$answer" = "Y" ] || die "uninstall cancelled"
  fi
  step "removing the portfolio deployment"
  systemctl disable --now "$SERVICE_NAME" >/dev/null 2>&1 || true
  rm -f "$SERVICE_UNIT"
  systemctl daemon-reload >/dev/null 2>&1 || true
  if command -v nginx >/dev/null 2>&1; then
    rm -f "$NGINX_AVAILABLE" "$NGINX_ENABLED"
    nginx -t >/dev/null 2>&1 && systemctl reload nginx >/dev/null 2>&1 || true
  fi
  rm -rf "$APP_ROOT"
  rm -f "$PORTFOLIO_BIN_LINK"
  if [ "$purge" -eq 1 ]; then
    rm -rf "$DATA_ROOT" "$CONF_DIR"
    ok "the data, backups, configuration and secrets were removed"
  else
    ok "the data, backups and configuration were preserved"
  fi
  ok "the deployment was removed"
}

cmd_version(){
  printf 'portfolio CLI 2.0.0\n'
  local version
  version="$(installed_version)"
  if [ -n "$version" ]; then
    printf 'installed release: %s\n' "$version"
  else
    printf 'installed release: none\n'
  fi
}

cmd_selftest(){
  local failed=0
  check(){
    if eval "$2" >/dev/null 2>&1; then printf '  ok   %s\n' "$1";
    else printf '  FAIL %s\n' "$1"; failed=$((failed+1)); fi
  }
  step "self test"
  check "the CLI parses" "bash -n \"\$0\""
  check "curl is installed" "command -v curl"
  check "tar is installed" "command -v tar"
  check "sha256sum is installed" "command -v sha256sum"
  check "the environment file carries the database path" "render_env_file secret password | grep -q '^DATABASE_URL=file:'"
  check "the environment file carries the session secret" "render_env_file secret password | grep -q '^SESSION_SECRET=secret$'"
  check "the systemd unit starts the current release" "render_systemd_unit | grep -q 'ExecStart=$CURRENT_LINK/bin/portfolio-start.sh'"
  check "the systemd unit runs as the service user" "render_systemd_unit | grep -q 'User=$SERVICE_USER'"
  check "the nginx site contains the domain" "DOMAIN=example.com render_nginx_site tls | sed 's|__DOMAIN__|example.com|g' | grep -q 'server_name example.com'"
  check "the nginx site proxies to the port" "PORT=4321 render_nginx_site tls | sed 's|__PORT__|4321|g' | grep -q 'proxy_pass http://127.0.0.1:4321'"
  check "the feed parser finds a candidate" "printf '<entry><link href=\"/releases/tag/v1.2.3-rc.4\"/></entry>' | parse_candidate_tag_from_feed | grep -q '^v1.2.3-rc.4$'"
  check "the json parser finds a stable tag" "printf '{\"tag_name\": \"v1.2.3\"}' | parse_stable_tag_from_json | grep -q '^v1.2.3$'"
  check "the archive name is correct" "[ \"\$(pack_asset_name v1.2.3-rc.4 linux-x64)\" = 'portfolio-server-v1.2.3-rc.4-linux-x64.tar.gz' ]"
  check "the release tag validator accepts stable tags" "is_valid_release_tag v1.2.3"
  check "the release tag validator accepts candidate tags" "is_valid_release_tag v1.2.3-rc.4"
  check "the release tag validator rejects path traversal" "! is_valid_release_tag ../v1.2.3"
  if [ "$failed" -eq 0 ]; then
    ok "the self test passed"
    return 0
  fi
  die "$failed self test checks failed"
}

main(){
  local command=""
  if [ $# -gt 0 ] && [ "${1#-}" = "$1" ]; then command="$1"; shift; fi
  [ -n "$command" ] || command="status"
  case "$command" in
    logs|restore|uninstall) EXTRA_ALLOWED=1 ;;
  esac
  parse_args "$@"
  case "$command" in
    install) cmd_install ;;
    update) cmd_update ;;
    apply-config) cmd_apply_config ;;
    status) cmd_status ;;
    logs) cmd_logs ;;
    backup) cmd_backup ;;
    restore) cmd_restore ;;
    doctor) cmd_doctor ;;
    uninstall) cmd_uninstall ;;
    version) cmd_version ;;
    selftest) cmd_selftest ;;
    help) usage ;;
    *) usage >&2; die "unknown command: $command" ;;
  esac
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
