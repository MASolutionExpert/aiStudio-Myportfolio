#!/usr/bin/env bash
set -Eeuo pipefail

VERSION="1.0.0"
REPO="MASolutionExpert/aiStudio-Myportfolio"
IMAGE_BASE="ghcr.io/massolutionexpert/aistudio-myportfolio"
INSTALL_DIR="${INSTALL_DIR:-/opt/portfolio}"
STATE_DIR="${STATE_DIR:-/var/lib/portfolio}"
ENV_FILE="$INSTALL_DIR/.env"
COMPOSE_FILE="$INSTALL_DIR/docker-compose.yml"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUNDLE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
. "$SCRIPT_DIR/apt-safe.sh"
FILES=(scripts/apt-safe.sh scripts/prerequisites.sh scripts/install.sh scripts/portfolio-tui.sh scripts/backup.sh scripts/restore-test.sh docker-compose.yml deploy/nginx/portfolio.conf.template)

log(){ printf '[portfolio] %s\n' "$*"; }
die(){ printf '[portfolio] ERROR: %s\n' "$*" >&2; exit 1; }
need_root(){ [ "$(id -u)" -eq 0 ] || die "Run this operation with sudo."; }
compose(){ docker compose --project-directory "$INSTALL_DIR" --env-file "$ENV_FILE" -f "$COMPOSE_FILE" "$@"; }
valid_password(){ [[ "$1" =~ ^[A-Za-z0-9!@#%^\&*()_+=.,:?-]{8,128}$ ]]; }
read_env(){ grep -m1 "^${1}=" "$ENV_FILE" 2>/dev/null | cut -d= -f2- || true; }
set_env(){
  local key="$1" value="$2"
  if grep -q "^${key}=" "$ENV_FILE"; then
    sed -i "s|^${key}=.*|${key}=${value}|" "$ENV_FILE"
  else
    printf '%s=%s\n' "$key" "$value" >> "$ENV_FILE"
  fi
  chmod 600 "$ENV_FILE"
}
set_install_state(){ set_env PORTFOLIO_INSTALL_STATE "$1"; }

help(){
  cat <<'EOF'
portfolio                 Open the interactive menu
portfolio install         Install (interactive) or recover an incomplete install
portfolio update          Update to the latest tested candidate
portfolio downgrade       Return to the latest Stable release
portfolio repair          Repair an interrupted or stopped installation
portfolio status          Show release and service health
portfolio logs            Follow application logs
portfolio backup          Create and verify a host-side backup
portfolio diagnostics     Create a diagnostic archive
portfolio list            List candidate and stable releases
portfolio rollback        Restore the previous deployment configuration
portfolio --version       Show manager version
EOF
}

install_prerequisites(){
  [ -f "$INSTALL_DIR/scripts/prerequisites.sh" ] || die "Prerequisite script missing. Run the one-line bootstrap installer."
  if command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1 && docker info >/dev/null 2>&1 && command -v sqlite3 >/dev/null 2>&1 && command -v tar >/dev/null 2>&1 && command -v sha256sum >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 && command -v curl >/dev/null 2>&1 && command -v openssl >/dev/null 2>&1 && command -v sudo >/dev/null 2>&1; then
    bash "$INSTALL_DIR/scripts/prerequisites.sh" --check
  else
    bash "$INSTALL_DIR/scripts/prerequisites.sh"
  fi
}

resolve_release(){
  local channel="$1" requested="${2:-}" data tag
  if [ -n "$requested" ]; then
    data="$(curl --retry 3 --connect-timeout 10 -fsSL "https://api.github.com/repos/$REPO/releases/tags/$requested")" || die "Release $requested was not found."
    [ "$(printf '%s' "$data" | jq -r '.draft')" = "false" ] || die "Release $requested is a draft."
    if [ "$channel" = candidate ]; then
      [ "$(printf '%s' "$data" | jq -r '.prerelease')" = "true" ] || die "$requested is not a test candidate."
    else
      [ "$(printf '%s' "$data" | jq -r '.prerelease')" = "false" ] || die "$requested is not Stable."
    fi
    tag="$requested"
  elif [ "$channel" = stable ]; then
    data="$(curl --retry 3 --connect-timeout 10 -fsSL "https://api.github.com/repos/$REPO/releases/latest")" || die "Could not retrieve the latest Stable release."
    tag="$(printf '%s' "$data" | jq -r '.tag_name // empty')"
  else
    data="$(curl --retry 3 --connect-timeout 10 -fsSL "https://api.github.com/repos/$REPO/releases?per_page=100")" || die "Could not retrieve test candidates."
    tag="$(printf '%s' "$data" | jq -r '[.[] | select(.draft == false and .prerelease == true) | select(.tag_name | test("^v[0-9]+\\.[0-9]+\\.[0-9]+-rc\\.[0-9]+$")) | select(any(.assets[]?; .name == "portfolio-bundle.sha256"))] | sort_by(.published_at) | last | .tag_name // empty')"
  fi
  [ -n "$tag" ] || die "No $channel release is available."
  if [ "$channel" = candidate ]; then
    [[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+-rc\.[0-9]+$ ]] || die "Invalid candidate tag: $tag"
  else
    [[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "Invalid Stable tag: $tag"
  fi
  printf '%s\n' "$tag"
}
image_for(){ printf '%s:%s\n' "$IMAGE_BASE" "$1"; }

download_bundle(){
  local tag="$1" stage release manifest_url file
  stage="$(mktemp -d "$INSTALL_DIR/.portfolio-bundle.XXXXXX")"
  mkdir -p "$stage/scripts" "$stage/deploy/nginx"
  release="$(curl --retry 3 --connect-timeout 10 -fsSL "https://api.github.com/repos/$REPO/releases/tags/$tag")" || { rm -rf "$stage"; die "Could not read release metadata for $tag."; }
  manifest_url="$(printf '%s' "$release" | jq -r '.assets[]? | select(.name == "portfolio-bundle.sha256") | .browser_download_url' | head -n1)"
  [ -n "$manifest_url" ] || { rm -rf "$stage"; die "Release $tag has no checksum manifest. Refusing unverified files."; }
  curl --retry 3 --connect-timeout 10 -fsSL "$manifest_url" -o "$stage/portfolio-bundle.sha256" || { rm -rf "$stage"; die "Could not download the checksum manifest."; }
  for file in "${FILES[@]}"; do
    mkdir -p "$stage/$(dirname "$file")"
    curl --retry 3 --connect-timeout 10 -fsSL "https://raw.githubusercontent.com/$REPO/$tag/$file" -o "$stage/$file" || { rm -rf "$stage"; die "Could not download $file. Installed files were not changed."; }
    grep -Fq "  $file" "$stage/portfolio-bundle.sha256" || { rm -rf "$stage"; die "Checksum manifest does not include $file."; }
  done
  (cd "$stage" && sha256sum -c portfolio-bundle.sha256) || { rm -rf "$stage"; die "Bundle checksum verification failed. Installed files were not changed."; }
  for file in "${FILES[@]}"; do
    if [[ "$file" == scripts/*.sh ]]; then install -m 0755 "$stage/$file" "$INSTALL_DIR/$file"; else install -m 0644 "$stage/$file" "$INSTALL_DIR/$file"; fi
  done
  rm -rf "$stage"
  log "Verified and installed deployment bundle $tag."
}

write_initial_env(){
  local image="$1" tag="$2" port="$3" domain="$4" tls="$5" cert_email="$6" admin_email="$7" admin_password="$8"
  local app_url="http://127.0.0.1:$port"
  if [ -n "$domain" ]; then
    if [ "$tls" = "1" ]; then app_url="https://$domain"; else app_url="http://$domain"; fi
  fi
  umask 077
  mkdir -p "$INSTALL_DIR" "$STATE_DIR"
  cat > "$ENV_FILE" <<EOF
NODE_ENV=production
HOST_PORT=$port
APP_URL=$app_url
SESSION_SECRET=$(openssl rand -hex 32)
REDIS_PASSWORD=$(openssl rand -hex 24)
AUTO_SEED=true
ADMIN_BOOTSTRAP_USERNAME=admin
ADMIN_BOOTSTRAP_EMAIL=$admin_email
ADMIN_BOOTSTRAP_PASSWORD=$admin_password
PORTFOLIO_RELEASE=$tag
PORTFOLIO_IMAGE=$image
REDIS_IMAGE=ghcr.io/massolutionexpert/aistudio-myportfolio-redis:7-alpine
DOMAIN=$domain
TLS_ENABLED=$tls
CERTIFICATE_EMAIL=$cert_email
PORTFOLIO_INSTALL_STATE=installing
EOF
  chmod 600 "$ENV_FILE"
  printf 'Username: admin\nEmail: %s\nPassword: %s\n' "$admin_email" "$admin_password" > /root/portfolio-admin-credentials.txt
  chmod 600 /root/portfolio-admin-credentials.txt
  log "Initial admin credentials saved in /root/portfolio-admin-credentials.txt (root-only)."
}

is_ready(){
  local port="$1"
  curl -fsS --max-time 4 "http://127.0.0.1:$port/api/readyz" 2>/dev/null | grep -q '"status":"ready"'
}
wait_ready(){
  local port="$1"
  for _ in $(seq 1 60); do
    is_ready "$port" && return 0
    sleep 3
  done
  return 1
}

configure_nginx(){
  local domain="$1" email="$2" tls="$3" port="$4" site
  [ -n "$domain" ] || return 0
  export DEBIAN_FRONTEND=noninteractive
  portfolio_apt_update_without_docker || die "Could not refresh Ubuntu/Debian package indexes for the web server."
  apt-get install -y nginx
  site="/etc/nginx/sites-available/portfolio"
  sed "s/__DOMAIN__/$domain/g; s/__PORT__/$port/g" "$INSTALL_DIR/deploy/nginx/portfolio.conf.template" > "$site"
  ln -sfn "$site" /etc/nginx/sites-enabled/portfolio
  nginx -t
  systemctl enable --now nginx
  systemctl reload nginx
  if [ "$tls" = "1" ]; then
    [[ "$email" =~ ^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$ ]] || die "A valid certificate email is required for HTTPS."
    apt-get install -y certbot python3-certbot-nginx
    certbot --nginx -d "$domain" --email "$email" --agree-tos --non-interactive --redirect
  fi
}

install_launcher(){
  cat > /usr/local/bin/portfolio <<'EOF'
#!/usr/bin/env bash
if [ "$(id -u)" -eq 0 ]; then exec bash /opt/portfolio/scripts/install.sh "$@"; fi
command -v sudo >/dev/null 2>&1 || { echo "sudo is required." >&2; exit 1; }
exec sudo bash /opt/portfolio/scripts/install.sh "$@"
EOF
  chmod 0755 /usr/local/bin/portfolio
}

PROMPT_PORT=""
PROMPT_DOMAIN=""
PROMPT_TLS="0"
PROMPT_CERT_EMAIL=""
PROMPT_ADMIN_EMAIL=""
PROMPT_PASSWORD=""
prompt_install(){
  local tls_choice="y" confirm=""
  [ -r /dev/tty ] || die "Interactive terminal required. Run the installer directly in a terminal."
  read -r -p "Domain name (leave blank for local-only HTTP): " PROMPT_DOMAIN </dev/tty
  if [ -n "$PROMPT_DOMAIN" ]; then
    [[ "$PROMPT_DOMAIN" =~ ^[A-Za-z0-9.-]+$ ]] || die "Invalid domain name."
    read -r -p "Enable HTTPS with Let's Encrypt? [Y/n]: " tls_choice </dev/tty
    PROMPT_TLS="1"
    [[ "$tls_choice" =~ ^[Nn]$ ]] && PROMPT_TLS="0"
    if [ "$PROMPT_TLS" = "1" ]; then
      read -r -p "Certificate contact email: " PROMPT_CERT_EMAIL </dev/tty
      [[ "$PROMPT_CERT_EMAIL" =~ ^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$ ]] || die "A valid certificate email is required."
    fi
  fi
  read -r -p "Application port [3000]: " entered_port </dev/tty
  PROMPT_PORT="${entered_port:-3000}"
  [[ "$PROMPT_PORT" =~ ^[0-9]+$ ]] && [ "$PROMPT_PORT" -ge 1 ] && [ "$PROMPT_PORT" -le 65535 ] || die "Port must be between 1 and 65535."
  read -r -p "Initial administrator email: " PROMPT_ADMIN_EMAIL </dev/tty
  [[ "$PROMPT_ADMIN_EMAIL" =~ ^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$ ]] || die "A valid administrator email is required."
  while true; do
    PROMPT_PASSWORD=""
    IFS= read -r -s -p "Initial administrator password (8-128 chars; no spaces): " PROMPT_PASSWORD </dev/tty
    printf '\n' > /dev/tty
    valid_password "$PROMPT_PASSWORD" || { printf '%s\n' "Use 8-128 characters; letters, numbers and common symbols are allowed, spaces are not." > /dev/tty; continue; }
    confirm=""
    IFS= read -r -s -p "Confirm password: " confirm </dev/tty
    printf '\n' > /dev/tty
    [ "$PROMPT_PASSWORD" = "$confirm" ] && break
    printf '%s\n' "Passwords do not match." > /dev/tty
  done
}
install_cmd(){
  need_root
  if [ -f "$ENV_FILE" ]; then
    local current_port
    current_port="$(read_env HOST_PORT)"; current_port="${current_port:-3000}"
    if is_ready "$current_port"; then
      log "Already installed and healthy. Choose Update from the menu."
      return 0
    fi
    if [ "$(read_env PORTFOLIO_INSTALL_STATE)" = "installing" ]; then
      log "An interrupted first installation was detected. Resuming the configured release safely."
      resume_install_cmd
    else
      log "An existing installation is stopped. Starting local-image repair; no data will be removed."
      repair_cmd
    fi
    return
  fi
  install_prerequisites
  mkdir -p "$INSTALL_DIR" "$STATE_DIR"
  local port domain tls cert_email admin_email password tag image
  prompt_install
  port="$PROMPT_PORT"; domain="$PROMPT_DOMAIN"; tls="$PROMPT_TLS"
  cert_email="$PROMPT_CERT_EMAIL"; admin_email="$PROMPT_ADMIN_EMAIL"; password="$PROMPT_PASSWORD"
  tag="$(resolve_release candidate)"
  download_bundle "$tag"
  image="$(image_for "$tag")"
  write_initial_env "$image" "$tag" "$port" "$domain" "$tls" "$cert_email" "$admin_email" "$password"
  compose config --quiet || die "Compose configuration is invalid. No containers were started."
  compose pull || die "Could not pull the published application images. No volumes were deleted."
  compose up -d --no-build || die "Could not start the application. Run portfolio diagnostics."
  wait_ready "$port" || { compose ps -a >&2 || true; compose logs --tail=150 app redis >&2 || true; die "Application did not become ready."; }
  configure_nginx "$domain" "$cert_email" "$tls" "$port"
  set_install_state complete
  install_launcher
  log "Installation completed: $tag"
}

resume_install_cmd(){
  need_root
  [ -f "$ENV_FILE" ] || die "No installation configuration exists."
  local port image tag domain tls cert_email
  port="$(read_env HOST_PORT)"; port="${port:-3000}"
  image="$(read_env PORTFOLIO_IMAGE)"
  tag="$(read_env PORTFOLIO_RELEASE)"
  [ -n "$image" ] || die "PORTFOLIO_IMAGE is missing; use Diagnostics before proceeding."
  log "Verifying a host-side backup before resuming the interrupted deployment."
  backup_cmd
  compose config --quiet || die "Compose configuration is invalid. No containers were changed."
  log "Pulling only the exact image recorded in the interrupted installation configuration."
  compose pull || die "Could not download the configured release image. Existing volumes were retained."
  compose up -d --no-build || die "Could not start the configured release. Existing volumes were retained."
  wait_ready "$port" || { compose ps -a >&2 || true; compose logs --tail=150 app redis >&2 || true; die "Application did not become ready. Use Diagnostics for the report."; }
  domain="$(read_env DOMAIN)"
  tls="$(read_env TLS_ENABLED)"
  cert_email="$(read_env CERTIFICATE_EMAIL)"
  configure_nginx "$domain" "$cert_email" "${tls:-0}" "$port"
  set_install_state complete
  install_launcher
  log "Interrupted installation resumed successfully: ${tag:-configured release}"
}

volume_mountpoint(){
  local volume="$1"
  [ -n "$volume" ] || return 1
  docker volume inspect -f '{{.Mountpoint}}' "$volume" 2>/dev/null
}
resolve_data_volume(){
  local destination="$1" compose_key="$2" container name matches count
  container="$(compose ps -aq app 2>/dev/null | head -n1 || true)"
  if [ -n "$container" ]; then
    if [ "$destination" = "/data/database" ]; then
      name="$(docker inspect -f '{{range .Mounts}}{{if eq .Destination "/data/database"}}{{.Name}}{{end}}{{end}}' "$container" 2>/dev/null || true)"
    else
      name="$(docker inspect -f '{{range .Mounts}}{{if eq .Destination "/data/storage"}}{{.Name}}{{end}}{{end}}' "$container" 2>/dev/null || true)"
    fi
    [ -n "$name" ] && { printf '%s\n' "$name"; return 0; }
  fi
  matches="$(docker volume ls -q --filter "label=com.docker.compose.volume=$compose_key" 2>/dev/null || true)"
  count="$(printf '%s\n' "$matches" | sed '/^$/d' | wc -l)"
  if [ "$count" -gt 1 ]; then
    die "Multiple Docker volumes match $compose_key. Refusing to guess which data volume to back up."
  fi
  name="$(printf '%s\n' "$matches" | head -n1)"
  [ -n "$name" ] && { printf '%s\n' "$name"; return 0; }
  return 1
}
backup_cmd(){
  need_root
  [ -f "$ENV_FILE" ] || die "No installation configuration exists."
  install_prerequisites
  [ -f "$INSTALL_DIR/scripts/backup.sh" ] || die "Host backup script is missing. Run the one-line bootstrap installer."
  local config db_volume storage_volume db_mount storage_mount output archive
  config="$(compose config --format json)" || die "Compose configuration is invalid; backup cannot identify the data volumes."
  db_volume="$(resolve_data_volume /data/database portfolio_database || true)"
  storage_volume="$(resolve_data_volume /data/storage portfolio_storage || true)"
  db_mount="$(volume_mountpoint "$db_volume" || true)"
  storage_mount="$(volume_mountpoint "$storage_volume" || true)"
  db_mount="${db_mount:-$STATE_DIR/nonexistent-database-volume}"
  storage_mount="${storage_mount:-$STATE_DIR/nonexistent-storage-volume}"
  mkdir -p "$STATE_DIR/backups"
  log "Backing up directly from Docker volume mountpoints. No application image or registry pull is used."
  output="$(DB_PATH="$db_mount/portfolio.sqlite" STORAGE_PATH="$storage_mount" BACKUP_DIR="$STATE_DIR/backups" bash "$INSTALL_DIR/scripts/backup.sh")" || die "Host-side backup failed. Update was stopped; application files and volumes were not changed."
  printf '%s\n' "$output"
  if printf '%s\n' "$output" | grep -qx 'PORTFOLIO_BACKUP_NOT_REQUIRED=1'; then
    log "Empty installation volumes: backup is not required."
    return 0
  fi
  archive="$(printf '%s\n' "$output" | sed -n 's/^PORTFOLIO_BACKUP_VERIFIED=//p' | tail -n1)"
  [ -n "$archive" ] && [ -s "$archive" ] || die "Backup script did not return a valid archive path."
  bash "$INSTALL_DIR/scripts/restore-test.sh" "$archive" || die "Restore verification failed. Update was stopped."
  log "Backup and restore verification passed: $archive"
}

save_previous(){
  cp -a "$ENV_FILE" "$STATE_DIR/env.previous"
  cp -a "$COMPOSE_FILE" "$STATE_DIR/docker-compose.previous"
}
switch_release(){
  local channel="$1" tag="$2" new_image="$3" port="$4"
  save_previous
  download_bundle "$tag"
  set_env PORTFOLIO_IMAGE "$new_image"
  set_env PORTFOLIO_RELEASE "$tag"
  set_install_state installing
  if ! compose config --quiet || ! compose pull || ! compose up -d --no-build || ! wait_ready "$port"; then
    log "Release activation failed. Restoring previous configuration and attempting to restart the previous image."
    cp -a "$STATE_DIR/env.previous" "$ENV_FILE"
    cp -a "$STATE_DIR/docker-compose.previous" "$COMPOSE_FILE"
    compose up -d --no-build --pull never || true
    compose ps -a >&2 || true
    compose logs --tail=150 app redis >&2 || true
    die "Release activation failed. Previous configuration was restored; persistent volumes were not removed."
  fi
  set_install_state complete
  log "Application switched to $channel release $tag."
}

update_cmd(){
  need_root
  [ -f "$ENV_FILE" ] || die "Not installed. Choose Install first."
  local tag image old_image port
  tag="$(resolve_release candidate)"
  image="$(image_for "$tag")"
  old_image="$(read_env PORTFOLIO_IMAGE)"
  [ "$image" != "$old_image" ] || { log "Already running the latest candidate ($tag)."; return 0; }
  port="$(read_env HOST_PORT)"; port="${port:-3000}"
  backup_cmd
  switch_release candidate "$tag" "$image" "$port"
}

downgrade_cmd(){
  need_root
  [ -f "$ENV_FILE" ] || die "Not installed."
  local tag image old_image port
  tag="$(resolve_release stable)"
  image="$(image_for "$tag")"
  old_image="$(read_env PORTFOLIO_IMAGE)"
  [ "$image" != "$old_image" ] || { log "Already running the latest Stable release ($tag)."; return 0; }
  port="$(read_env HOST_PORT)"; port="${port:-3000}"
  log "Creating and verifying a backup before switching to Stable."
  backup_cmd
  switch_release stable "$tag" "$image" "$port"
  log "Note: application image rollback does not automatically reverse database schema migrations."
}

repair_cmd(){
  need_root
  [ -f "$ENV_FILE" ] || die "No installation configuration exists. Choose Install first."
  install_prerequisites
  local port image
  port="$(read_env HOST_PORT)"; port="${port:-3000}"
  image="$(read_env PORTFOLIO_IMAGE)"
  [ -n "$image" ] || die "PORTFOLIO_IMAGE is missing from .env."
  compose config --quiet || die "Compose configuration is invalid. No containers were changed."
  log "Repair will use only locally cached images; it will not contact Docker Hub."
  compose up -d --no-build --pull never || die "Configured image is not cached or service could not start. Choose Update to use a published GHCR image."
  if ! wait_ready "$port"; then
    compose ps -a >&2 || true
    compose logs --tail=150 app redis >&2 || true
    die "Application did not become ready. No volume or database was deleted."
  fi
  if [ -n "$(read_env DOMAIN)" ]; then
    configure_nginx "$(read_env DOMAIN)" "$(read_env CERTIFICATE_EMAIL)" "$(read_env TLS_ENABLED)" "$port"
  fi
  set_install_state complete
  install_launcher
  log "Repair completed. Existing data volumes were retained."
}

status_cmd(){
  [ -f "$ENV_FILE" ] || die "Not installed."
  printf 'Release: %s\nImage: %s\n' "$(read_env PORTFOLIO_RELEASE)" "$(read_env PORTFOLIO_IMAGE)"
  compose ps -a
  local port
  port="$(read_env HOST_PORT)"; port="${port:-3000}"
  if is_ready "$port"; then log "Readiness: READY"; else log "Readiness: NOT READY"; return 1; fi
}
logs_cmd(){ [ -f "$ENV_FILE" ] || die "Not installed."; compose logs --tail=150 -f app redis; }
doctor_cmd(){
  echo "Manager: $VERSION"
  echo "Install directory: $INSTALL_DIR"
  docker --version 2>/dev/null || true
  docker compose version 2>/dev/null || true
  sqlite3 --version 2>/dev/null || true
  [ -f "$ENV_FILE" ] && echo "Environment: present (secrets hidden)" || echo "Environment: missing"
  [ ! -f "$ENV_FILE" ] || compose ps -a 2>/dev/null || true
}

diagnostics_cmd(){
  need_root
  local stamp tmp out
  stamp="$(date -u +%Y%m%dT%H%M%SZ)"
  mkdir -p "$STATE_DIR/reports"
  tmp="$(mktemp -d)"
  out="$STATE_DIR/reports/portfolio-diagnostics-$stamp.tar.gz"
  {
    echo "generated_at_utc=$stamp"
    echo "manager_version=$VERSION"
    uname -a
    [ ! -r /etc/os-release ] || cat /etc/os-release
    echo; echo "[disk]"; df -h
    echo; echo "[memory]"; free -h
    echo; echo "[docker]"; docker --version 2>&1 || true; docker compose version 2>&1 || true; docker info 2>&1 | head -n 80 || true
    echo; echo "[network]"; ss -lntp 2>&1 || true
  } > "$tmp/system.txt"
  if [ -f "$ENV_FILE" ]; then
    sed -E 's/^([^=]*(PASSWORD|SECRET|TOKEN|KEY)[^=]*)=.*/\1=[REDACTED]/I' "$ENV_FILE" > "$tmp/env-redacted.txt"
    compose ps -a > "$tmp/containers.txt" 2>&1 || true
    compose images > "$tmp/images.txt" 2>&1 || true
    compose logs --no-color --tail=300 > "$tmp/application-logs.txt" 2>&1 || true
    compose config --quiet > "$tmp/compose-validation.txt" 2>&1 || true
  else
    echo "No .env found" > "$tmp/install-state.txt"
  fi
  journalctl -u docker --no-pager -n 200 > "$tmp/docker-journal.txt" 2>&1 || true
  journalctl -u nginx --no-pager -n 100 > "$tmp/nginx-journal.txt" 2>&1 || true
  systemctl status docker nginx --no-pager > "$tmp/services.txt" 2>&1 || true
  nginx -t > "$tmp/nginx-validation.txt" 2>&1 || true
  tar -czf "$out" -C "$tmp" .
  chmod 600 "$out"
  sha256sum "$out" > "$out.sha256"
  rm -rf "$tmp"
  log "Diagnostic archive: $out"
  log "SHA-256: $(awk '{print $1}' "$out.sha256")"
  log "Review the archive before sharing; logs may contain personal or operational information."
}

list_cmd(){
  local data
  data="$(curl --retry 3 --connect-timeout 10 -fsSL "https://api.github.com/repos/$REPO/releases?per_page=100")" || die "GitHub Releases API unavailable."
  printf '%s' "$data" | jq -r '.[] | select(.draft == false) | [if .prerelease then "CANDIDATE" else "STABLE" end, .tag_name, (.published_at // "")] | @tsv'
}

rollback_cmd(){
  need_root
  [ -s "$STATE_DIR/env.previous" ] && [ -s "$STATE_DIR/docker-compose.previous" ] || die "No previous deployment snapshot exists."
  log "Creating a verified backup before restoring the previous deployment configuration."
  backup_cmd
  cp -a "$STATE_DIR/env.previous" "$ENV_FILE"
  cp -a "$STATE_DIR/docker-compose.previous" "$COMPOSE_FILE"
  compose up -d --no-build --pull never || die "Previous image could not be restarted. Data volumes were not changed."
  log "Previous deployment configuration restored. Check database compatibility; schema rollback is not automatic."
}

selftest(){
  bash -n "$0"
  for file in "${FILES[@]}"; do [ -f "$BUNDLE_ROOT/$file" ] || die "Required file missing: $file"; done
  bash "$BUNDLE_ROOT/scripts/prerequisites.sh" --selftest
  bash "$BUNDLE_ROOT/scripts/backup.sh" --selftest
  bash "$BUNDLE_ROOT/scripts/restore-test.sh" --selftest
  log "Manager selftest: passed"
}

main(){
  local cmd="${1:-menu}"
  [ $# -eq 0 ] || shift
  case "$cmd" in
    menu) exec bash "$INSTALL_DIR/scripts/portfolio-tui.sh";;
    install) install_cmd "$@";;
    update) update_cmd "$@";;
    downgrade) downgrade_cmd "$@";;
    repair) repair_cmd;;
    backup) backup_cmd;;
    status) status_cmd;;
    logs) logs_cmd;;
    doctor) doctor_cmd;;
    diagnostics) diagnostics_cmd;;
    list) list_cmd;;
    rollback) rollback_cmd;;
    selftest) selftest;;
    --version) echo "$VERSION";;
    --help|-h|help) help;;
    *) die "Unknown command: $cmd";;
  esac
}
main "$@"
