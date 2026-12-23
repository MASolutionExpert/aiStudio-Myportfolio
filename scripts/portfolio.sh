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
DOWNLOAD="https://github.com/$REPO/releases/download"
RAW="https://raw.githubusercontent.com/$REPO"

APP_ROOT="${APP_ROOT:-/opt/portfolio}"
RELEASES_DIR="$APP_ROOT/releases"
CURRENT_LINK="$APP_ROOT/current"
CLI_HOME="$APP_ROOT/bin"
CLI_FILE="$CLI_HOME/portfolio"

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
CHANNEL="candidate"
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
CONFIRM_YES=0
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
  portfolio rollback [--release=TAG] restore the previous code release
  portfolio status                service, version, health and disk usage
  portfolio logs [--follow]       the service journal
  portfolio backup                database + media + configuration backup
  portfolio restore <file>        restore a backup and restart
  portfolio doctor                diagnose a broken installation
  portfolio uninstall [--purge]   remove the deployment (confirmation required)
  portfolio rollback [--release=TAG] restore an earlier installed code release
  portfolio version               the installed version
  portfolio selftest              self test, without touching the system

Install and update flags:
  --domain=NAME            public domain name (enables TLS)
  --email=ADDRESS          certificate contact address
  --admin-user=NAME        first administrator user name (default admin)
  --admin-password=SECRET  first administrator password
  --port=PORT              local application port (default 3000)
  --channel=candidate|stable    release line to install (default candidate)
  --release=TAG            install one exact release tag
  --no-tls                 serve plain HTTP only
  --unattended             never ask a question
  --yes                    confirm destructive operations in automation
  --help                   this text
HELP
}

parse_args(){
  while [ $# -gt 0 ]; do
    case "$1" in
      --domain=*) DOMAIN="${1#*=}" ;;
      --email=*) CERT_EMAIL="${1#*=}" ;;
      --admin-user=*) ADMIN_USER="${1#*=}" ;;
      --admin-password=*) ADMIN_PASSWORD="${1#*=}"; warn "passing --admin-password on the command line may expose it in process listings; prefer the interactive prompt" ;;
      --port=*) PORT="${1#*=}" ;;
      --channel=*) CHANNEL="${1#*=}" ;;
      --release=*) REQUESTED_TAG="${1#*=}" ;;
      --no-tls) TLS_MODE="no" ;;
      --unattended) UNATTENDED=1 ;;
      --yes|-y) CONFIRM_YES=1 ;;
      --help|-h) usage; exit 0 ;;
      --version) printf 'portfolio 2.1.0\n'; exit 0 ;;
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

check_network_preflight(){
  local port
  for port in "$PORT"; do
    if ss -H -ltn 2>/dev/null | awk -v suffix=":$port" '$4 ~ (suffix "$") { found=1 } END { exit !found }'; then
      die "application port $port is already in use"
    fi
  done
  if [ -n "$DOMAIN" ]; then
    for port in 80; do
      if ss -H -ltn 2>/dev/null | awk -v suffix=":$port" '$4 ~ (suffix "$") { found=1 } END { exit !found }'; then
        die "port $port is already in use; stop the conflicting service before configuring nginx"
      fi
    done
    if [ "$TLS_MODE" != "no" ]; then
      port=443
      if ss -H -ltn 2>/dev/null | awk -v suffix=":$port" '$4 ~ (suffix "$") { found=1 } END { exit !found }'; then
        die "port 443 is already in use; stop the conflicting service before configuring TLS"
      fi
    fi
    if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -q '^Status: active'; then
      warn "UFW is active. Verify inbound TCP 80 and 443 are allowed; the installer will not change firewall or SSH rules."
    fi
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
    tag="$(printf '%s' "$json" | grep -o '"tag_name": *"v[0-9][0-9.]*-rc\.[0-9][0-9]*"' | sed 's/.*"\([^"]*\)"$/\1/' | head -n 1 || true)"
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

resolve_release_tag(){
  local tag=""
  if [ -n "$REQUESTED_TAG" ]; then tag="$REQUESTED_TAG"
  else
    case "$CHANNEL" in
      stable) tag="$(latest_stable_tag || true)" ;;
      candidate) tag="$(latest_candidate_tag || true)" ;;
      *) return 1 ;;
    esac
  fi
  [ -n "$tag" ] || return 1
  validate_release_tag "$tag" || return 1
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
  local archive="$1" tag="$2" tmp target listing entry
  validate_release_tag "$tag" || die "invalid release tag: $tag"
  tmp="$(mktemp -d)"
  target="$RELEASES_DIR/$tag"
  listing="$tmp/archive.list"
  tar -tzf "$archive" > "$listing" 2>/dev/null || { rm -rf "$tmp"; die "the runtime pack is not a valid gzip tar archive"; }
  tar -tvzf "$archive" 2>/dev/null | awk '
    {
      kind=substr($1,1,1)
      if (kind == "h") { bad=1; next }
      if (kind == "l") {
        arrow=index($0," -> ")
        if (!arrow) { bad=1; next }
        path=substr($0,1,arrow-1)
        sub(/^.* /,"",path)
        target=substr($0,arrow+4)
        if (target ~ /^\//) { bad=1; next }
        n=split(path,p,"/"); depth=0
        for (i=1;i<n;i++) if (p[i]!="" && p[i]!=".") depth++
        n=split(target,t,"/")
        for (i=1;i<=n;i++) {
          if (t[i]=="" || t[i]==".") continue
          if (t[i]=="..") depth--
          else depth++
        }
        if (depth < 1) bad=1
      }
    }
    END { exit bad }
  ' || { rm -rf "$tmp"; die "runtime pack contains a hard link or an unsafe symbolic link"; }
  while IFS= read -r entry; do
    case "$entry" in portfolio|portfolio/|portfolio/*) ;; *) rm -rf "$tmp"; die "unsafe path in runtime pack: $entry" ;; esac
    case "/$entry/" in */../*|*/./*) rm -rf "$tmp"; die "unsafe path in runtime pack: $entry" ;; esac
    [[ "$entry" != /* ]] || { rm -rf "$tmp"; die "absolute path in runtime pack"; }
  done < "$listing"
  tar -xzf "$archive" -C "$tmp" || { rm -rf "$tmp"; die "the runtime pack could not be extracted"; }
  if [ ! -f "$tmp/portfolio/VERSION" ] || [ "$(head -n 1 "$tmp/portfolio/VERSION" | tr -d '\r\n')" != "$tag" ]; then
    rm -rf "$tmp"
    die "the runtime pack is incomplete or its VERSION does not match the requested tag"
  fi
  rm -rf "$target"
  install -d -m 0755 "$target"
  cp -a "$tmp/portfolio/." "$target/"
  rm -rf "$tmp"
  chown -R "$SERVICE_USER:$SERVICE_USER" "$target"
  chmod -R a+rX "$target"
  printf '%s' "$target"
}

sync_cli_from_release(){
  local release_dir="$1" source="$1/app/scripts/portfolio.sh" staged="$CLI_FILE.new"
  if [ ! -f "$source" ]; then
    warn "release $(basename "$release_dir") does not contain a bundled management CLI; keeping the current CLI"
    return 0
  fi
  install -m 0755 "$source" "$staged" || return 1
  mv -f "$staged" "$CLI_FILE" || return 1
  ln -sfn "$CLI_FILE" /usr/local/bin/portfolio || return 1
}

installed_version(){
  if [ -f "$CURRENT_LINK/VERSION" ]; then
    head -n 1 "$CURRENT_LINK/VERSION" | tr -d '\r\n'
  fi
}

load_installed_port(){
  [ -f "$ENV_FILE" ] || return 0
  local configured
  configured="$(sed -n 's/^PORT=//p' "$ENV_FILE" | head -n 1)"
  [[ "$configured" =~ ^[0-9]{1,5}$ ]] && [ "$configured" -ge 1 ] && [ "$configured" -le 65535 ] || die "the installed configuration contains an invalid PORT"
  PORT="$configured"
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
ADMIN_BOOTSTRAP_PASSWORD=\"$password\"
AUTO_SEED=true
CACHE_TTL=300
UPLOAD_MAX_SIZE=26214400
REDIS_URL=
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
Restart=on-failure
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
    listen 443 ssl;
    listen [::]:443 ssl;
    server_name __DOMAIN__;

    ssl_certificate     /etc/letsencrypt/live/__DOMAIN__/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/__DOMAIN__/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_session_cache shared:SSL:10m;
    ssl_session_timeout 1d;

    client_max_body_size 26m;

    location / {
        proxy_pass http://127.0.0.1:__PORT__;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Host $host;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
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

    location ^~ /.well-known/acme-challenge/ {
        root /var/www/html;
        default_type "text/plain";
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
        proxy_set_header Connection "upgrade";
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
  render_nginx_site "$mode" | sed -e "s|__DOMAIN__|$DOMAIN|g" -e "s|__PORT__|$PORT|g" > "$target"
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

wait_for_health(){
  local url="http://127.0.0.1:$PORT/api/readyz" deadline=$((SECONDS + ${1:-120}))
  while [ "$SECONDS" -lt "$deadline" ]; do
    if curl -fsS --max-time 5 "$url" >/dev/null 2>&1; then return 0; fi
    sleep 2
  done
  return 1
}

service_journal(){
  journalctl -u "$SERVICE_NAME" -n "${1:-40}" --no-pager >&2 || true
}

validate_release_tag(){
  local tag="${1:-}"
  [[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+(-rc\.[0-9]+)?$ ]]
}
validate_archive_entries(){
  local archive="$1" listing="$2" entry
  tar -tzf "$archive" > "$listing" 2>/dev/null || return 1
  tar -tvzf "$archive" 2>/dev/null | awk 'substr($1,1,1) == "l" || substr($1,1,1) == "h" { bad=1 } END { exit bad }' || return 1
  [ -s "$listing" ] || return 1
  while IFS= read -r entry; do
    case "$entry" in payload|payload/|payload/*) ;; *) return 1 ;; esac
    case "/$entry/" in */../*|*/./*) return 1 ;; esac
    [[ "$entry" != /* ]] || return 1
  done < "$listing"
  grep -Eq '^payload/database/portfolio\.sqlite$' "$listing" || return 1
  grep -Eq '^payload/config/portfolio\.env$' "$listing" || return 1
  grep -Eq '^payload/storage(/|$)' "$listing" || return 1
}

verify_backup(){
  local archive="$1" sidecar="$1.sha256" listing="$2" expected
  [ -f "$archive" ] || die "the backup '$archive' does not exist"
  [ -f "$sidecar" ] || die "the backup checksum manifest is missing: $sidecar"
  expected="$(basename "$archive")"
  awk -v expected="$expected" 'NR == 1 && $1 ~ /^[0-9a-fA-F]{64}$/ && $2 == expected { ok=1; next } { bad=1 } END { exit !(ok && !bad) }' "$sidecar" \
    || die "the backup checksum manifest is invalid"
  ( cd "$(dirname "$archive")" && sha256sum -c "$(basename "$sidecar")" >/dev/null 2>&1 ) \
    || die "the checksum of the backup does not match"
  validate_archive_entries "$archive" "$listing" \
    || die "the backup archive is incomplete, unsafe or has an unsupported structure"
}

create_backup(){
  local stamp tmp archive sidecar listing
  [ -f "$DB_FILE" ] || { warn "database file is missing; refusing an incomplete backup"; return 1; }
  [ -f "$ENV_FILE" ] || { warn "configuration file is missing; refusing an incomplete backup"; return 1; }
  [ -d "$STORAGE_DIR" ] || { warn "storage directory is missing; refusing an incomplete backup"; return 1; }
  stamp="$(date -u +%Y%m%dT%H%M%SZ)-$$"
  tmp="$(mktemp -d "$BACKUP_DIR/.backup.XXXXXX")" || return 1
  mkdir -p "$tmp/payload/database" "$tmp/payload/storage" "$tmp/payload/config"
  if command -v sqlite3 >/dev/null 2>&1; then
    sqlite3 "$DB_FILE" ".backup '$tmp/payload/database/portfolio.sqlite'" >/dev/null 2>&1 || { rm -rf "$tmp"; return 1; }
  else
    cp -a "$DB_FILE" "$tmp/payload/database/portfolio.sqlite" || { rm -rf "$tmp"; return 1; }
  fi
  sqlite3 "$tmp/payload/database/portfolio.sqlite" 'PRAGMA integrity_check;' 2>/dev/null | grep -q '^ok$' || { rm -rf "$tmp"; return 1; }
  cp -a "$STORAGE_DIR/." "$tmp/payload/storage/" || { rm -rf "$tmp"; return 1; }
  cp -a "$ENV_FILE" "$tmp/payload/config/portfolio.env" || { rm -rf "$tmp"; return 1; }
  archive="$BACKUP_DIR/portfolio-backup-$stamp.tar.gz"
  sidecar="$archive.sha256"
  listing="$tmp/archive.list"
  tar -czf "$tmp/archive.tar.gz" -C "$tmp" payload || { rm -rf "$tmp"; return 1; }
  validate_archive_entries "$tmp/archive.tar.gz" "$listing" || { rm -rf "$tmp"; return 1; }
  mv "$tmp/archive.tar.gz" "$archive" || { rm -rf "$tmp"; return 1; }
  ( cd "$BACKUP_DIR" && sha256sum "$(basename "$archive")" > "$tmp/checksum" ) || { rm -f "$archive"; rm -rf "$tmp"; return 1; }
  mv "$tmp/checksum" "$sidecar" || { rm -f "$archive"; rm -rf "$tmp"; return 1; }
  chmod 0600 "$archive" "$sidecar"
  rm -rf "$tmp"
  printf '%s' "$archive"
}

restore_backup(){
  local archive="$1" skip_prebackup="${2:-no}" tmp listing prebackup restored_port old_port
  local staged_db staged_storage staged_env old_db old_storage old_env
  tmp="$(mktemp -d "$DATA_ROOT/.restore.XXXXXX")" || return 1
  listing="$tmp/archive.list"
  verify_backup "$archive" "$listing"
  mkdir -p "$tmp/extracted"
  tar -xzf "$archive" -C "$tmp/extracted" || { rm -rf "$tmp"; die "the backup could not be extracted"; }
  [ -s "$tmp/extracted/payload/database/portfolio.sqlite" ] && [ -f "$tmp/extracted/payload/config/portfolio.env" ] && [ -d "$tmp/extracted/payload/storage" ] \
    || { rm -rf "$tmp"; die "backup is missing database, storage or configuration"; }
  sqlite3 "$tmp/extracted/payload/database/portfolio.sqlite" 'PRAGMA integrity_check;' 2>/dev/null | grep -q '^ok$' \
    || { rm -rf "$tmp"; die "database inside backup failed SQLite integrity_check"; }
  restored_port="$(sed -n 's/^PORT=//p' "$tmp/extracted/payload/config/portfolio.env" | head -n 1)"
  [[ "$restored_port" =~ ^[0-9]{1,5}$ ]] && [ "$restored_port" -ge 1 ] && [ "$restored_port" -le 65535 ] \
    || { rm -rf "$tmp"; die "backup configuration contains an invalid application port"; }
  if [ "$skip_prebackup" = "no" ]; then
    prebackup="$(create_backup)" || { rm -rf "$tmp"; die "could not create pre-restore backup; restore cancelled"; }
    ok "pre-restore backup created: $prebackup"
  else
    prebackup="$archive (the update's pre-change backup)"
  fi
  staged_db="$tmp/staged-database.sqlite"; staged_storage="$tmp/staged-storage"; staged_env="$CONF_DIR/.portfolio.env.restore.$$"
  old_db="$tmp/previous-database.sqlite"; old_storage="$tmp/previous-storage"; old_env="$tmp/previous-portfolio.env"
  cp -a "$tmp/extracted/payload/database/portfolio.sqlite" "$staged_db" || { rm -rf "$tmp"; return 1; }
  cp -a "$tmp/extracted/payload/storage" "$staged_storage" || { rm -rf "$tmp"; return 1; }
  cp -a "$tmp/extracted/payload/config/portfolio.env" "$staged_env" || { rm -rf "$tmp"; return 1; }
  chown "$SERVICE_USER:$SERVICE_USER" "$staged_db"
  chown -R "$SERVICE_USER:$SERVICE_USER" "$staged_storage"
  chmod 0640 "$staged_env"; chown "root:$SERVICE_USER" "$staged_env"
  old_port="$PORT"
  systemctl stop "$SERVICE_NAME" >/dev/null 2>&1 || { rm -f "$staged_env"; rm -rf "$tmp"; die "could not stop service safely"; }
  if [ -f "$DB_FILE" ] && ! mv "$DB_FILE" "$old_db"; then
    systemctl start "$SERVICE_NAME" >/dev/null 2>&1 || true
    rm -rf "$tmp"; die "could not stage the current database; restore cancelled"
  fi
  if [ -d "$STORAGE_DIR" ] && ! mv "$STORAGE_DIR" "$old_storage"; then
    [ ! -f "$old_db" ] || mv "$old_db" "$DB_FILE"
    systemctl start "$SERVICE_NAME" >/dev/null 2>&1 || true
    rm -rf "$tmp"; die "could not stage the current media; restore cancelled"
  fi
  if [ -f "$ENV_FILE" ] && ! cp -a "$ENV_FILE" "$old_env"; then
    [ ! -f "$old_db" ] || mv "$old_db" "$DB_FILE"
    [ ! -d "$old_storage" ] || mv "$old_storage" "$STORAGE_DIR"
    systemctl start "$SERVICE_NAME" >/dev/null 2>&1 || true
    rm -rf "$tmp"; die "could not stage the current configuration; restore cancelled"
  fi
  if ! mv "$staged_db" "$DB_FILE" || ! mv "$staged_storage" "$STORAGE_DIR" || ! mv "$staged_env" "$ENV_FILE"; then
    warn "restore swap failed; reverting previous files"
    rm -f "$DB_FILE" "$ENV_FILE"; rm -rf "$STORAGE_DIR"
    [ ! -f "$old_db" ] || mv "$old_db" "$DB_FILE"
    [ ! -d "$old_storage" ] || mv "$old_storage" "$STORAGE_DIR"
    [ ! -f "$old_env" ] || cp -a "$old_env" "$ENV_FILE"
    systemctl start "$SERVICE_NAME" >/dev/null 2>&1 || true
    rm -rf "$tmp"; return 1
  fi
  PORT="$restored_port"
  if systemctl start "$SERVICE_NAME" >/dev/null 2>&1 && wait_for_health "$HEALTH_TIMEOUT"; then
    rm -rf "$tmp"; ok "database, media and configuration restored; service is healthy"; return 0
  fi
  warn "restored service is unhealthy; rolling back to pre-restore files"
  service_journal 40
  if ! systemctl stop "$SERVICE_NAME" >/dev/null 2>&1; then
    warn "could not stop the restored service; previous files are retained in $tmp and the pre-restore backup is $prebackup"
    return 1
  fi
  rm -f "$DB_FILE" "$ENV_FILE"; rm -rf "$STORAGE_DIR"
  [ ! -f "$old_db" ] || mv "$old_db" "$DB_FILE"
  [ ! -d "$old_storage" ] || mv "$old_storage" "$STORAGE_DIR"
  [ ! -f "$old_env" ] || cp -a "$old_env" "$ENV_FILE"
  chown "root:$SERVICE_USER" "$ENV_FILE" 2>/dev/null || true
  chmod 0640 "$ENV_FILE" 2>/dev/null || true
  PORT="$old_port"
  systemctl start "$SERVICE_NAME" >/dev/null 2>&1 || true
  wait_for_health "$HEALTH_TIMEOUT" || warn "pre-restore service did not recover; pre-restore backup: $prebackup"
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

cmd_install(){
  require_root
  detect_os
  local arch tag work archive target secret generated=""
  arch="$(detect_arch)"
  step "portfolio installation"
  info "system: ${PRETTY_NAME:-unknown}"
  info "architecture: $arch"
  if [ -e "$CURRENT_LINK" ] || [ -f "$ENV_FILE" ]; then
    die "this server already has an installation (version $(installed_version)). Use 'portfolio update' or 'portfolio uninstall'."
  fi
  [[ "$PORT" =~ ^[0-9]{1,5}$ ]] && [ "$PORT" -ge 1 ] && [ "$PORT" -le 65535 ] || die "invalid application port: $PORT"
  ensure_packages
  command -v nginx >/dev/null 2>&1 || die "nginx is required; refusing to expose the application directly on a public interface"
  command -v certbot >/dev/null 2>&1 || { [ "$TLS_MODE" = "no" ] || [ -z "$DOMAIN" ]; } || die "certbot is required for a TLS installation"
  ensure_service_user
  ensure_dirs
  if [ -z "$DOMAIN" ]; then DOMAIN="$(ask 'Public domain name (empty = local only): ' '')"; fi
  if [ -n "$DOMAIN" ]; then
    [[ "$DOMAIN" =~ ^([A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)+[A-Za-z]{2,63}$ ]] || die "invalid domain name: $DOMAIN"
    getent ahosts "$DOMAIN" >/dev/null 2>&1 || die "DNS for $DOMAIN does not resolve; configure its A/AAAA record before installing"
  fi
  check_network_preflight
  if [ -n "$DOMAIN" ] && [ "$TLS_MODE" != "no" ]; then
    if [ -z "$CERT_EMAIL" ]; then CERT_EMAIL="$(ask 'Certificate contact email: ' '')"; fi
    [ -n "$CERT_EMAIL" ] || die "a certificate contact email is required (--email=ADDRESS)"
  fi
  if [ -z "$ADMIN_USER" ]; then ADMIN_USER="$(ask 'Administrator user name [admin]: ' 'admin')"; fi
  if [ -z "$ADMIN_EMAIL" ]; then ADMIN_EMAIL="$(ask 'Administrator email: ' '')"; fi
  if [ -z "$ADMIN_PASSWORD" ]; then
    ADMIN_PASSWORD="$(ask_secret 'Administrator password (empty = generated): ')"
    if [ -z "$ADMIN_PASSWORD" ]; then ADMIN_PASSWORD="$(random_password)"; generated="yes"; fi
  fi
  case "$ADMIN_PASSWORD" in
    *\"*|*\\*|*$'\n'*) die "the administrator password must not contain a double quote, a backslash or a newline" ;;
  esac
  tag="$(resolve_release_tag || true)"
  [ -n "$tag" ] || die "no release could be resolved - check that this server can reach github.com"
  info "release: $tag"
  work="$(mktemp -d)"
  archive="$(download_pack "$tag" "$arch" "$work")"
  target="$(extract_pack "$archive" "$tag")"
  rm -rf "$work"
  ok "the runtime pack is unpacked in $target"
  secret="$(random_secret)"
  render_env_file "$secret" "$ADMIN_PASSWORD" > "$ENV_FILE.new"
  chmod 0640 "$ENV_FILE.new"
  chown "root:$SERVICE_USER" "$ENV_FILE.new"
  mv -f "$ENV_FILE.new" "$ENV_FILE"
  ok "the configuration is written to $ENV_FILE"
  render_systemd_unit > "$SERVICE_UNIT"
  chmod 0644 "$SERVICE_UNIT"
  systemctl daemon-reload
  systemctl enable "$SERVICE_NAME" >/dev/null 2>&1 || die "could not enable the portfolio systemd service"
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
  if [ -n "$DOMAIN" ] && command -v nginx >/dev/null 2>&1; then
    step "configuring nginx for $DOMAIN"
    write_nginx_site http
    systemctl enable nginx >/dev/null 2>&1 || die "could not enable nginx"
    systemctl reload nginx >/dev/null 2>&1 || systemctl restart nginx
    if [ "$TLS_MODE" != "no" ]; then
      info "requesting a certificate for $DOMAIN"
      if certbot --nginx -d "$DOMAIN" -m "$CERT_EMAIL" --non-interactive --agree-tos --redirect >/dev/null 2>&1; then
        write_nginx_site tls
        systemctl reload nginx >/dev/null 2>&1 || systemctl restart nginx
        ok "the TLS certificate is installed for $DOMAIN"
      else
        service_journal 40
        die "TLS certificate issuance failed. Installation is not complete and the site must not be treated as secure; fix DNS/firewall and retry certbot."
      fi
    fi
  elif [ -n "$DOMAIN" ]; then
    warn "nginx is not available; the application is reachable on port $PORT only"
  fi
  [ -f "$0" ] || die "the deployment CLI source file is missing"
  install -m 0755 "$0" "$CLI_FILE" || die "could not install the portfolio CLI"
  ln -sfn "$CLI_FILE" /usr/local/bin/portfolio || die "could not create /usr/local/bin/portfolio"
  step "the installation is complete"
  if [ -n "$DOMAIN" ]; then
    if [ "$TLS_MODE" = "no" ]; then printf '  URL        : http://%s\n' "$DOMAIN"; else printf '  URL        : https://%s\n' "$DOMAIN"; fi
  else
    printf '  URL        : http://127.0.0.1:%s\n' "$PORT"
  fi
  printf '  version    : %s\n' "$tag"
  printf '  administrator : %s <%s>\n' "$ADMIN_USER" "$ADMIN_EMAIL"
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
  load_installed_port
  arch="$(detect_arch)"
  tag="$(resolve_release_tag || true)"
  [ -n "$tag" ] || die "no release could be resolved - check that this server can reach github.com"
  if [ "$tag" = "$current" ]; then ok "the server already runs $current"; return 0; fi
  step "updating $current to $tag"
  backup="$(create_backup || true)"
  [ -n "$backup" ] || die "the backup failed - the update was cancelled to protect the data"
  ok "a verified backup was created: $backup"
  work="$(mktemp -d)"
  archive="$(download_pack "$tag" "$arch" "$work")"
  target="$(extract_pack "$archive" "$tag")"
  rm -rf "$work"
  systemctl stop "$SERVICE_NAME" >/dev/null 2>&1 || die "could not stop the service safely; update cancelled"
  if ! ln -sfnT "$target" "$CURRENT_LINK"; then
    systemctl start "$SERVICE_NAME" >/dev/null 2>&1 || true
    die "could not switch the active release symlink; update cancelled"
  fi
  if systemctl start "$SERVICE_NAME" && wait_for_health "$HEALTH_TIMEOUT" && sync_cli_from_release "$target"; then
    ok "the service now runs $tag"
    prune_releases 2
  else
    warn "the new release did not become healthy - rolling back to $current"
    systemctl stop "$SERVICE_NAME" >/dev/null 2>&1 || die "the failed release is still running; stop it manually before restoring backup $backup"
    ln -sfnT "$RELEASES_DIR/$current" "$CURRENT_LINK"
    sync_cli_from_release "$RELEASES_DIR/$current" || warn "could not restore the previous management CLI"
    restore_backup "$backup" --no-prebackup || warn "the automatic restore failed - use: portfolio restore $backup"
    systemctl start "$SERVICE_NAME" >/dev/null 2>&1 || true
    die "the update failed and was rolled back to $current"
  fi
}

# --------------------------------------------------------------------------
# operations
# --------------------------------------------------------------------------

cmd_status(){
  load_installed_port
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
  health="$(curl -fsS --max-time 5 "http://127.0.0.1:$PORT/api/readyz" 2>/dev/null || true)"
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
  local archive="${EXTRA_ARGS[0]:-}"
  [ -n "$archive" ] || die "usage: portfolio restore <backup-file>"
  [ -f "$archive" ] || archive="$BACKUP_DIR/$archive"
  [ -f "$archive" ] || die "the backup '$archive' does not exist"
  load_installed_port
  confirm_destructive "Restore $archive? Current data will first be backed up."
  step "restoring $archive"
  restore_backup "$archive" || die "the service did not become healthy after the restore"
  ok "the backup was restored and the service is healthy"
}

cmd_doctor(){
  load_installed_port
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
  check "the configuration is owned by root:portfolio with mode 640" "[ \"\$(stat -c '%a:%U:%G' $ENV_FILE 2>/dev/null)\" = \"640:root:$SERVICE_USER\" ]"
  check "the database file exists" "[ -f $DB_FILE ]"
  check "the database passes the integrity check" "command -v sqlite3 >/dev/null 2>&1 && sqlite3 $DB_FILE 'PRAGMA integrity_check;' | grep -q '^ok$'"
  check "the storage directory is writable" "[ -d $STORAGE_DIR ] && [ -w $STORAGE_DIR ]"
  check "the readiness endpoint answers" "curl -fsS --max-time 5 http://127.0.0.1:$PORT/api/readyz"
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

confirm_destructive(){
  local prompt="$1" expected="${2:-yes}" answer=""
  if [ "$CONFIRM_YES" -eq 1 ]; then return 0; fi
  if [ ! -r /dev/tty ]; then die "confirmation is required; rerun interactively or pass --yes after reviewing the operation"; fi
  if [ "$expected" = "PURGE" ]; then
    read -r -p "$prompt Type PURGE to continue: " answer < /dev/tty || answer=""
    [ "$answer" = "PURGE" ] || die "operation cancelled"
  else
    read -r -p "$prompt [y/N] " answer < /dev/tty || answer=""
    [[ "$answer" =~ ^[Yy]([Ee][Ss])?$ ]] || die "operation cancelled"
  fi
}

cmd_uninstall(){
  require_root
  local purge=0 a
  for a in "${EXTRA_ARGS[@]:-}"; do
    [ -n "$a" ] || continue
    case "$a" in
      --purge) purge=1 ;;
      *) die "unknown option for uninstall: $a" ;;
    esac
  done
  if [ "$purge" -eq 1 ]; then
    confirm_destructive "This permanently deletes the database, media, backups and secrets." "PURGE"
  else
    confirm_destructive "Remove the application while keeping database, media, backups and secrets?"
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
  rm -f /usr/local/bin/portfolio
  if [ "$purge" -eq 1 ]; then
    rm -rf "$DATA_ROOT" "$CONF_DIR"
    ok "the database, media, backups and secrets were removed"
  else
    ok "database, media, backups and secrets were kept in $DATA_ROOT and $CONF_DIR"
  fi
  ok "the deployment was removed"
}

cmd_rollback(){
  require_root
  local current target backup d
  current="$(installed_version)"
  [ -n "$current" ] || die "there is no installed release to roll back"
  load_installed_port
  target="${REQUESTED_TAG:-${EXTRA_ARGS[0]:-}}"
  if [ -z "$target" ]; then
    while IFS= read -r d; do
      d="${d##* }"
      d="$(basename "$d")"
      [ "$d" = "$current" ] && continue
      target="$d"
      break
    done < <(find "$RELEASES_DIR" -mindepth 1 -maxdepth 1 -type d -printf '%T@ %p\n' 2>/dev/null | sort -rn)
  fi
  [ -n "$target" ] || die "no previous release is available"
  validate_release_tag "$target" || die "invalid rollback release tag: $target"
  [ "$target" != "$current" ] || die "the requested rollback target is already active"
  [ -f "$RELEASES_DIR/$target/VERSION" ] || die "release $target is not installed locally"
  confirm_destructive "Rollback application code from $current to $target? A database backup will be created first."
  backup="$(create_backup)" || die "could not create a pre-rollback backup; rollback cancelled"
  ok "pre-rollback backup created: $backup"
  systemctl stop "$SERVICE_NAME" >/dev/null 2>&1 || die "could not stop the service"
  if ! ln -sfnT "$RELEASES_DIR/$target" "$CURRENT_LINK"; then
    systemctl start "$SERVICE_NAME" >/dev/null 2>&1 || true
    die "could not switch the active release symlink; rollback cancelled"
  fi
  if systemctl start "$SERVICE_NAME" >/dev/null 2>&1 && wait_for_health "$HEALTH_TIMEOUT" && sync_cli_from_release "$RELEASES_DIR/$target"; then
    ok "application code rolled back to $target"
    info "database schema was not reversed; review migration compatibility before relying on this rollback"
    return 0
  fi
  warn "rollback target did not become healthy; restoring code release $current"
  service_journal 40
  systemctl stop "$SERVICE_NAME" >/dev/null 2>&1 || die "the rollback target is still running; stop it manually before switching back"
  ln -sfnT "$RELEASES_DIR/$current" "$CURRENT_LINK"
  sync_cli_from_release "$RELEASES_DIR/$current" || warn "could not restore the previous management CLI"
  systemctl start "$SERVICE_NAME" >/dev/null 2>&1 || true
  wait_for_health "$HEALTH_TIMEOUT" || warn "the previous release did not recover; pre-rollback backup: $backup"
  die "rollback to $target failed; code pointer returned to $current"
}

cmd_version(){
  printf 'portfolio CLI 2.1.0\n'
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
  check "release tag validator accepts a candidate" "validate_release_tag v1.2.3-rc.4"
  check "release tag validator rejects path traversal" "! validate_release_tag ../v1.2.3"
  local test_tmp
  test_tmp="$(mktemp -d)"
  mkdir -p "$test_tmp/payload/database" "$test_tmp/payload/config" "$test_tmp/payload/storage"
  : > "$test_tmp/payload/database/portfolio.sqlite"
  : > "$test_tmp/payload/config/portfolio.env"
  : > "$test_tmp/payload/storage/asset.bin"
  tar -czf "$test_tmp/safe.tar.gz" -C "$test_tmp" payload
  check "backup archive validator accepts a valid archive" "validate_archive_entries '$test_tmp/safe.tar.gz' '$test_tmp/safe.list'"
  tar -czf "$test_tmp/unsafe.tar.gz" --transform="s|payload/storage|payload/../escape|" -C "$test_tmp" payload
  check "backup archive validator rejects path traversal" "! validate_archive_entries '$test_tmp/unsafe.tar.gz' '$test_tmp/unsafe.list'"
  rm -rf "$test_tmp"
  check "the archive name is correct" "[ \"\$(pack_asset_name v1.2.3-rc.4 linux-x64)\" = 'portfolio-server-v1.2.3-rc.4-linux-x64.tar.gz' ]"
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
    logs|restore|uninstall|rollback) EXTRA_ALLOWED=1 ;;
  esac
  parse_args "$@"
  case "$command" in
    install) cmd_install ;;
    update) cmd_update ;;
    rollback) cmd_rollback ;;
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

main "$@"
