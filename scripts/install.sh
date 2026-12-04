#!/usr/bin/env bash
set -Eeuo pipefail

VERSION="0.7.0"
REPO="MASolutionExpert/aiStudio-Myportfolio"
IMAGE_BASE="ghcr.io/massolutionexpert/aistudio-myportfolio"
INSTALL_DIR="${INSTALL_DIR:-/opt/portfolio}"
STATE_DIR="/var/lib/portfolio"
ENV_FILE="$INSTALL_DIR/.env"
CHANNEL=""

log(){ printf '[portfolio] %s\n' "$*"; }
die(){ printf '[portfolio] ERROR: %s\n' "$*" >&2; exit 1; }
need_root(){ [ "${EUID:-$(id -u)}" -eq 0 ] || die "Run with sudo."; }
compose(){ docker compose --project-directory "$INSTALL_DIR" --env-file "$ENV_FILE" "$@"; }

help(){
cat <<'EOF'
Usage:
  portfolio install [--channel prerelease|stable] [--version TAG] [--domain DOMAIN] [--email EMAIL] [--no-tls] [--port PORT]
  portfolio list [all|prerelease|stable]
  portfolio update [--version TAG] | status | logs | doctor | backup | rollback
  portfolio --version | --help
EOF
}

install_prerequisites(){
  command -v apt-get >/dev/null 2>&1 || die "This installer supports Ubuntu/Debian with apt."
  apt-get update
  DEBIAN_FRONTEND=noninteractive apt-get install -y ca-certificates curl jq openssl
  if ! command -v docker >/dev/null 2>&1 || ! docker compose version >/dev/null 2>&1; then
    DEBIAN_FRONTEND=noninteractive apt-get install -y docker.io docker-compose-v2
    systemctl enable --now docker
  fi
}

release_tag(){
  local channel="$1" data
  if [ "$channel" = prerelease ]; then
    data="$(curl -fsSL "https://api.github.com/repos/$REPO/releases?per_page=50")" || die "GitHub Releases API unavailable."
    printf '%s' "$data" | jq -r '[.[] | select(.prerelease == true and .draft == false)] | sort_by(.published_at) | last | .tag_name // empty'
  else
    curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" | jq -r '.tag_name // empty'
  fi
}

resolve_release(){
  local channel="$1" requested="${2:-}" tag data expected_pre=false
  if [ -n "$requested" ]; then
    tag="$requested"; data="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/tags/$tag")" || die "Release $tag not found."
    [ "$(printf '%s' "$data" | jq -r '.draft')" = false ] || die "$tag is a draft."
    [ "$channel" = prerelease ] && expected_pre=true
    [ "$(printf '%s' "$data" | jq -r '.prerelease')" = "$expected_pre" ] || die "$tag is not in channel $channel."
  else tag="$(release_tag "$channel")"; fi
  [ -n "$tag" ] || die "No $channel release exists."
  if [ "$channel" = prerelease ]; then [[ "$tag" =~ ^pre-[0-9a-f]{12}$ ]] || die "Invalid pre-release tag: $tag"
  else [[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+([.-][0-9A-Za-z.-]+)?$ ]] || die "Invalid stable tag: $tag"; fi
  printf '%s\n' "$tag"
}
image_for(){
  local channel="$1" tag="$2"
  if [ "$channel" = prerelease ]; then printf '%s:sha-%s\n' "$IMAGE_BASE" "${tag#pre-}"
  else printf '%s:%s\n' "$IMAGE_BASE" "$tag"; fi
}
download_bundle(){
  local ref="$1" base="https://raw.githubusercontent.com/$REPO/$1"
  mkdir -p "$INSTALL_DIR/scripts" "$INSTALL_DIR/deploy/nginx"
  curl -fsSL "$base/docker-compose.yml" -o "$INSTALL_DIR/docker-compose.yml"
  curl -fsSL "$base/scripts/install.sh" -o "$INSTALL_DIR/scripts/install.sh"
  curl -fsSL "$base/scripts/backup.sh" -o "$INSTALL_DIR/scripts/backup.sh"
  curl -fsSL "$base/deploy/nginx/portfolio.conf.template" -o "$INSTALL_DIR/deploy/nginx/portfolio.conf.template"
  chmod 755 "$INSTALL_DIR/scripts/install.sh" "$INSTALL_DIR/scripts/backup.sh"
}

write_env(){
  local channel="$1" image="$2" tag="$3" port="$4" domain="$5" no_tls="$6"
  if [ ! -f "$ENV_FILE" ]; then
    umask 077
    mkdir -p "$INSTALL_DIR" "$STATE_DIR"
    local admin_pass
    admin_pass="$(openssl rand -hex 24)"
    cat > "$ENV_FILE" <<EOF
NODE_ENV=production
HOST_PORT=$port
APP_URL=http://127.0.0.1:$port
SESSION_SECRET=$(openssl rand -hex 32)
REDIS_PASSWORD=$(openssl rand -hex 24)
AUTO_SEED=true
ADMIN_BOOTSTRAP_USERNAME=admin
ADMIN_BOOTSTRAP_EMAIL=admin@example.com
ADMIN_BOOTSTRAP_PASSWORD=$admin_pass
IMAGE_TAG=$channel
PORTFOLIO_RELEASE=$tag
PORTFOLIO_IMAGE=$image
REDIS_IMAGE=ghcr.io/massolutionexpert/aistudio-myportfolio-redis:7-alpine
PULL_POLICY=always
EOF
    printf 'Username: admin\nPassword: %s\n' "$admin_pass" > /root/portfolio-admin-credentials.txt
    chmod 600 /root/portfolio-admin-credentials.txt
    log "Initial admin credentials saved to /root/portfolio-admin-credentials.txt (root-only)."
  else
    sed -i "s|^IMAGE_TAG=.*|IMAGE_TAG=$channel|" "$ENV_FILE"
    sed -i "s|^PORTFOLIO_IMAGE=.*|PORTFOLIO_IMAGE=$image|" "$ENV_FILE"
    sed -i "s|^PULL_POLICY=.*|PULL_POLICY=always|" "$ENV_FILE"
  fi
  if [ -n "$domain" ]; then
    local scheme=https
    [ "$no_tls" -eq 1 ] && scheme=http
    sed -i "s|^APP_URL=.*|APP_URL=$scheme://$domain|" "$ENV_FILE"
  fi
  chmod 600 "$ENV_FILE"
}

wait_ready(){
  local port="$1" i
  for i in $(seq 1 60); do
    if curl -fsS "http://127.0.0.1:$port/api/readyz" 2>/dev/null | grep -q '"status":"ready"'; then return 0; fi
    sleep 3
  done
  return 1
}

configure_nginx(){
  local domain="$1" email="$2" no_tls="$3" port="$4"
  [ -n "$domain" ] || return 0
  DEBIAN_FRONTEND=noninteractive apt-get install -y nginx
  local site="/etc/nginx/sites-available/portfolio"
  sed "s/__DOMAIN__/$domain/g; s/__PORT__/$port/g" "$INSTALL_DIR/deploy/nginx/portfolio.conf.template" > "$site"
  ln -sfn "$site" /etc/nginx/sites-enabled/portfolio
  nginx -t
  systemctl enable --now nginx
  systemctl reload nginx
  if [ "$no_tls" -eq 0 ]; then
    [ -n "$email" ] || die "--email is required when TLS is enabled."
    DEBIAN_FRONTEND=noninteractive apt-get install -y certbot python3-certbot-nginx
    certbot --nginx -d "$domain" --email "$email" --agree-tos --non-interactive --redirect
  fi
}

install_launcher(){
  cat > /usr/local/bin/portfolio <<'EOF'
#!/usr/bin/env bash
if [ "$(id -u)" -eq 0 ]; then exec bash /opt/portfolio/scripts/install.sh "$@"; fi
exec sudo bash /opt/portfolio/scripts/install.sh "$@"
EOF
  chmod 755 /usr/local/bin/portfolio
}

install_cmd(){
  local channel=prerelease domain="" email="" no_tls=0 port=3000 requested=""
  while [ $# -gt 0 ]; do
    case "$1" in
      --channel) channel="$2"; shift 2;;
      --version) requested="$2"; shift 2;;
      --domain) domain="$2"; shift 2;;
      --email) email="$2"; shift 2;;
      --no-tls) no_tls=1; shift;;
      --port) port="$2"; shift 2;;
      *) die "Unknown install option: $1";;
    esac
  done
  [ "$channel" = prerelease ] || [ "$channel" = stable ] || die "Channel must be prerelease or stable."
  [[ "$port" =~ ^[0-9]+$ ]] && [ "$port" -ge 1 ] && [ "$port" -le 65535 ] || die "Port must be between 1 and 65535."
  if [ -n "$domain" ]; then [[ "$domain" =~ ^[A-Za-z0-9.-]+$ ]] || die "Invalid domain."; [ "$no_tls" -eq 1 ] || [ -n "$email" ] || die "--email is required when TLS is enabled."; fi
  need_root
  install_prerequisites
  mkdir -p "$INSTALL_DIR" "$STATE_DIR"
  local tag image
  tag="$(resolve_release "$channel" "$requested")"
  image="$(image_for "$channel" "$tag")"
  download_bundle "$tag"
  write_env "$channel" "$image" "$tag" "$port" "$domain" "$no_tls"
  compose config --quiet
  compose pull
  compose up -d
  wait_ready "$port" || die "Application did not become ready. Run: portfolio logs"
  configure_nginx "$domain" "$email" "$no_tls" "$port"
  install_launcher
  log "Installed $tag on channel $channel."
}

backup_cmd(){
  need_root
  [ -f "$ENV_FILE" ] || die "Not installed."
  compose exec -T app ./scripts/backup.sh || die "Backup failed; operation aborted."
}

update_cmd(){
  need_root
  [ -f "$ENV_FILE" ] || die "Not installed."
  local channel old_image port tag new_image requested=""
  while [ $# -gt 0 ]; do case "$1" in --version) requested="$2"; shift 2;; *) die "Unknown update option: $1";; esac; done
  channel="$(grep '^IMAGE_TAG=' "$ENV_FILE" | cut -d= -f2-)"
  old_image="$(grep '^PORTFOLIO_IMAGE=' "$ENV_FILE" | cut -d= -f2-)"
  port="$(grep '^HOST_PORT=' "$ENV_FILE" | cut -d= -f2-)"
  tag="$(resolve_release "$channel" "$requested")"
  new_image="$(image_for "$channel" "$tag")"
  [ "$new_image" != "$old_image" ] || { log "Already on latest $channel release ($tag)."; return; }
  backup_cmd
  cp "$ENV_FILE" "$STATE_DIR/env.previous"
  cp "$INSTALL_DIR/docker-compose.yml" "$STATE_DIR/docker-compose.previous"
  download_bundle "$tag"
  sed -i "s|^PORTFOLIO_IMAGE=.*|PORTFOLIO_IMAGE=$new_image|" "$ENV_FILE"
  if grep -q '^PORTFOLIO_RELEASE=' "$ENV_FILE"; then sed -i "s|^PORTFOLIO_RELEASE=.*|PORTFOLIO_RELEASE=$tag|" "$ENV_FILE"; else printf 'PORTFOLIO_RELEASE=%s\\n' "$tag" >> "$ENV_FILE"; fi
  if ! compose config --quiet || ! compose pull || ! compose up -d || ! wait_ready "$port"; then
    log "Update failed; restoring previous image and compose configuration."
    cp "$STATE_DIR/env.previous" "$ENV_FILE"
    cp "$STATE_DIR/docker-compose.previous" "$INSTALL_DIR/docker-compose.yml"
    compose up -d || true
    die "Update failed. Previous application image was restarted; inspect migration state before further action."
  fi
  log "Updated successfully to $tag."
}

list_cmd(){
  local channel="${1:-all}" data
  case "$channel" in all|prerelease|stable) ;; *) die "Usage: portfolio list [all|prerelease|stable]";; esac
  data="$(curl -fsSL "https://api.github.com/repos/$REPO/releases?per_page=100")" || die "GitHub Releases API unavailable."
  printf '%s' "$data" | jq -r --arg channel "$channel" '.[] | select(.draft == false) | select($channel == "all" or ($channel == "prerelease" and .prerelease == true) or ($channel == "stable" and .prerelease == false)) | [if .prerelease then "PRE" else "STABLE" end, .tag_name, (.published_at // "")] | @tsv'
}
status_cmd(){
  [ -f "$ENV_FILE" ] || die "Not installed."
  printf 'Channel: '; grep '^IMAGE_TAG=' "$ENV_FILE" | cut -d= -f2-
  printf 'Release: '; grep '^PORTFOLIO_RELEASE=' "$ENV_FILE" | cut -d= -f2- || true
  compose ps
}
logs_cmd(){ compose logs --tail=150 -f; }
doctor_cmd(){
  echo "Installer: $VERSION"
  echo "Install: $INSTALL_DIR"
  docker --version 2>/dev/null || true
  docker compose version 2>/dev/null || true
  [ -f "$ENV_FILE" ] && echo "Environment file: present (secrets hidden)" || echo "Environment file: missing"
  compose ps 2>/dev/null || true
}
selftest(){
  bash -n "$0"
  [ -f docker-compose.yml ] || die "docker-compose.yml missing"
  [ -f deploy/nginx/portfolio.conf.template ] || die "Nginx template missing"
  [ -f scripts/backup.sh ] || die "backup script missing"
  log "selftest: passed"
}
main(){
  local cmd="${1:-help}"; shift || true
  case "$cmd" in
    --version) echo "$VERSION";;
    --help|help|-h) help;;
    install) install_cmd "$@";;
    update) update_cmd "$@";;
    list) list_cmd "$@";;
    backup) backup_cmd;;
    status) status_cmd;;
    logs) logs_cmd;;
    doctor) doctor_cmd;;
    selftest) selftest;;
    rollback)
      need_root
      [ -f "$STATE_DIR/env.previous" ] || die "No previous deployment snapshot."
      cp "$STATE_DIR/env.previous" "$ENV_FILE"
      [ ! -f "$STATE_DIR/docker-compose.previous" ] || cp "$STATE_DIR/docker-compose.previous" "$INSTALL_DIR/docker-compose.yml"
      compose up -d
      log "Previous image reference restored. Database restore may be required if the migration changed schema incompatibly."
      ;;
    *) die "Unknown command: $cmd";;
  esac
}
main "$@"
