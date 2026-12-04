#!/usr/bin/env bash
set -Eeuo pipefail

VERSION="0.7.0"
REPO="MASolutionExpert/aiStudio-Myportfolio"
IMAGE_BASE="ghcr.io/massolutionexpert/aistudio-myportfolio"
INSTALL_DIR="${INSTALL_DIR:-/opt/portfolio}"
STATE_DIR="/var/lib/portfolio"
ENV_FILE="$INSTALL_DIR/.env"

log(){ printf '[portfolio] %s\n' "$*"; }
die(){ printf '[portfolio] ERROR: %s\n' "$*" >&2; exit 1; }
valid_admin_password(){
  # Safe .env/Compose-compatible alphabet: symbols are allowed, but quotes, backslashes,
  # dollar expansion, and whitespace are deliberately excluded.
  [[ "$1" =~ ^[A-Za-z0-9!@#%^\&*()_+=.,:?-]{8,128}$ ]]
}
need_root(){ [ "${EUID:-$(id -u)}" -eq 0 ] || die "Run with sudo."; }
compose(){ docker compose --project-directory "$INSTALL_DIR" --env-file "$ENV_FILE" "$@"; }
compose_env(){ local env_file="$1"; shift; docker compose --project-directory "$INSTALL_DIR" --env-file "$env_file" "$@"; }

help(){
cat <<'EOF'
Usage:
  portfolio                 Open interactive TUI
  portfolio install         Install latest tested candidate (interactive)
  portfolio update          Update to latest tested candidate
  portfolio downgrade       Return to latest stable application image
  portfolio repair          Recover an incomplete/stopped installation
  portfolio status | logs | doctor | diagnostics | backup | rollback
  portfolio --version | --help
EOF
}

install_prerequisites(){
  local helper="$INSTALL_DIR/scripts/prerequisites.sh"
  [ -f "$helper" ] || die "Prerequisites helper is missing. Re-run the one-line bootstrap command."
  chmod 755 "$helper"
  if command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
    bash "$helper" --check
  else
    bash "$helper"
  fi
}

release_tag(){
  local kind="${1:-candidate}" data
  if [ "$kind" = stable ]; then
    curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" | jq -r '.tag_name // empty'
  else
    data="$(curl -fsSL "https://api.github.com/repos/$REPO/releases?per_page=100")" || die "GitHub Releases API unavailable."
    printf '%s' "$data" | jq -r '[.[] | select(.prerelease == true and .draft == false) | select(.tag_name | test("^v[0-9]+\\.[0-9]+\\.[0-9]+-rc\\.[0-9]+$")) | select(any(.assets[]?; .name == "portfolio-bundle.sha256"))] | sort_by(.published_at) | last | .tag_name // empty'
  fi
}
resolve_release(){
  local kind="${1:-candidate}" requested="${2:-}" tag data expected_pre=true
  if [ -n "$requested" ]; then
    tag="$requested"
    data="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/tags/$tag")" || die "Release $tag not found."
    [ "$(printf '%s' "$data" | jq -r '.draft')" = false ] || die "$tag is a draft."
    if [ "$kind" = stable ]; then expected_pre=false; fi
    [ "$(printf '%s' "$data" | jq -r '.prerelease')" = "$expected_pre" ] || die "$tag is not an eligible $kind release."
  else tag="$(release_tag "$kind")"; fi
  [ -n "$tag" ] || die "No $kind release exists."
  if [ "$kind" = candidate ]; then [[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+-rc\.[0-9]+$ ]] || die "Invalid candidate tag: $tag"
  else [[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "Invalid stable tag: $tag"; fi
  printf '%s\n' "$tag"
}
image_for(){
  local tag="$1"
  printf '%s:%s\n' "$IMAGE_BASE" "$tag"
}
download_bundle(){
  local ref="$1" keep_manager="${2:-replace}" base="https://raw.githubusercontent.com/$REPO/$1" stage
  stage="$(mktemp -d "$INSTALL_DIR/.bundle.XXXXXX")"
  mkdir -p "$stage/scripts" "$stage/deploy/nginx" "$INSTALL_DIR/scripts" "$INSTALL_DIR/deploy/nginx"
  local release_json manifest_url
  local files=(scripts/prerequisites.sh scripts/install.sh scripts/portfolio-tui.sh scripts/backup.sh scripts/restore-test.sh docker-compose.yml deploy/nginx/portfolio.conf.template)
  release_json="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/tags/$ref")" || { rm -rf "$stage"; die "Could not read release metadata for $ref."; }
  manifest_url="$(printf '%s' "$release_json" | jq -r '.assets[]? | select(.name == "portfolio-bundle.sha256") | .browser_download_url' | head -n 1)"
  # Older pre-manifest releases remain installable for compatibility, but are explicitly
  # marked as legacy. All new candidates and newly promoted Stable releases carry a manifest.
  if [ -n "$manifest_url" ]; then
    curl -fsSL "$manifest_url" -o "$stage/portfolio-bundle.sha256" || { rm -rf "$stage"; die "Could not download checksum manifest for $ref."; }
  else
    log "WARNING: $ref is a legacy release without a checksum manifest."
  fi
  for file in "${files[@]}"; do
    mkdir -p "$stage/$(dirname "$file")"
    if ! curl -fsSL "$base/$file" -o "$stage/$file"; then
      if [ -z "$manifest_url" ] && [ "$file" = "scripts/prerequisites.sh" ] && [ -f "$INSTALL_DIR/scripts/prerequisites.sh" ]; then
        cp "$INSTALL_DIR/scripts/prerequisites.sh" "$stage/scripts/prerequisites.sh"
      else
        rm -rf "$stage"
        die "Could not download $file for $ref; installed files were left untouched."
      fi
    fi
  done
  if [ -n "$manifest_url" ]; then
    for file in "${files[@]}"; do
      grep -Fq "  $file" "$stage/portfolio-bundle.sha256" || { rm -rf "$stage"; die "Checksum manifest for $ref is missing $file."; }
    done
    (cd "$stage" && sha256sum -c portfolio-bundle.sha256) || { rm -rf "$stage"; die "Checksum verification failed for release $ref."; }
  fi
  chmod 755 "$stage/scripts/"*.sh
  if [ "$keep_manager" != "keep" ]; then
    mv "$stage/scripts/prerequisites.sh" "$INSTALL_DIR/scripts/prerequisites.sh"
    mv "$stage/scripts/install.sh" "$INSTALL_DIR/scripts/install.sh"
    mv "$stage/scripts/portfolio-tui.sh" "$INSTALL_DIR/scripts/portfolio-tui.sh"
    mv "$stage/scripts/backup.sh" "$INSTALL_DIR/scripts/backup.sh"
    mv "$stage/scripts/restore-test.sh" "$INSTALL_DIR/scripts/restore-test.sh"
  fi
  mv "$stage/docker-compose.yml" "$INSTALL_DIR/docker-compose.yml"
  mv "$stage/deploy/nginx/portfolio.conf.template" "$INSTALL_DIR/deploy/nginx/portfolio.conf.template"
  rm -rf "$stage"
}
write_env(){
  local image="$1" tag="$2" port="$3" domain="$4" no_tls="$5" admin_email="$6" cert_email="$7" admin_pass="$8"
  if [ ! -f "$ENV_FILE" ]; then
    umask 077
    mkdir -p "$INSTALL_DIR" "$STATE_DIR"
    cat > "$ENV_FILE" <<EOF
NODE_ENV=production
HOST_PORT=$port
APP_URL=http://127.0.0.1:$port
SESSION_SECRET=$(openssl rand -hex 32)
REDIS_PASSWORD=$(openssl rand -hex 24)
AUTO_SEED=true
ADMIN_BOOTSTRAP_USERNAME=admin
ADMIN_BOOTSTRAP_EMAIL=$admin_email
ADMIN_BOOTSTRAP_PASSWORD=$admin_pass
PORTFOLIO_RELEASE=$tag
PORTFOLIO_IMAGE=$image
REDIS_IMAGE=ghcr.io/massolutionexpert/aistudio-myportfolio-redis:7-alpine
PULL_POLICY=always
DOMAIN=$domain
TLS_ENABLED=$((1-no_tls))
CERTIFICATE_EMAIL=$cert_email
PORTFOLIO_INSTALL_STATE=installing
EOF
    printf 'Username: admin\nEmail: %s\nPassword: %s\n' "$admin_email" "$admin_pass" > /root/portfolio-admin-credentials.txt
    chmod 600 /root/portfolio-admin-credentials.txt
    log "Initial admin credentials saved to /root/portfolio-admin-credentials.txt (root-only)."
  else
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

is_ready(){
  local port="$1"
  curl -fsS --max-time 4 "http://127.0.0.1:$port/api/readyz" 2>/dev/null | grep -q '"status":"ready"'
}
wait_ready(){
  local port="$1" i
  for i in $(seq 1 60); do
    if is_ready "$port"; then return 0; fi
    sleep 3
  done
  return 1
}
set_install_state(){
  local state="$1"
  if grep -q '^PORTFOLIO_INSTALL_STATE=' "$ENV_FILE"; then
    sed -i "s|^PORTFOLIO_INSTALL_STATE=.*|PORTFOLIO_INSTALL_STATE=$state|" "$ENV_FILE"
  else
    printf 'PORTFOLIO_INSTALL_STATE=%s\n' "$state" >> "$ENV_FILE"
  fi
  chmod 600 "$ENV_FILE"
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

repair_cmd(){
  need_root
  [ -f "$ENV_FILE" ] || die "No installation configuration exists. Choose Install first."
  install_prerequisites
  local port domain email tls_enabled no_tls
  port="$(grep '^HOST_PORT=' "$ENV_FILE" | cut -d= -f2- || true)"
  port="${port:-3000}"
  domain="$(grep '^DOMAIN=' "$ENV_FILE" | cut -d= -f2- || true)"
  email="$(grep '^CERTIFICATE_EMAIL=' "$ENV_FILE" | cut -d= -f2- || true)"
  tls_enabled="$(grep '^TLS_ENABLED=' "$ENV_FILE" | cut -d= -f2- || true)"
  no_tls=1
  [ "$tls_enabled" = "1" ] && no_tls=0

  log "Validating the saved deployment configuration..."
  compose config --quiet || die "Compose configuration is invalid. No containers were changed."
  log "Pulling the exact image versions already recorded in .env..."
  compose pull || die "Could not pull the configured images. Existing configuration and data were preserved."
  compose up -d || {
    compose ps -a >&2 || true
    compose logs --no-color --tail=120 app redis >&2 || true
    die "Could not start the configured deployment. Review the container logs above."
  }
  if ! wait_ready "$port"; then
    compose ps -a >&2 || true
    compose logs --no-color --tail=200 app redis >&2 || true
    die "The application did not become ready. No volumes or database files were deleted."
  fi
  if [ -n "$domain" ]; then
    if [ "$no_tls" -eq 0 ] && [ -z "$email" ]; then
      log "WARNING: TLS email is missing from this older installation; application is healthy but Nginx/Certbot was not changed."
    else
      configure_nginx "$domain" "$email" "$no_tls" "$port"
    fi
  fi
  set_install_state complete
  install_launcher
  log "Recovery completed. The existing database and persistent volumes were retained."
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
  need_root
  local domain="" email="" no_tls=0 port=3000 requested="" admin_email="" admin_pass=""
  # Detect an existing or interrupted install before asking for credentials again.
  if [ -f "$ENV_FILE" ]; then
    local existing_port existing_state
    existing_port="$(grep '^HOST_PORT=' "$ENV_FILE" | cut -d= -f2- || true)"
    existing_port="${existing_port:-3000}"
    existing_state="$(grep '^PORTFOLIO_INSTALL_STATE=' "$ENV_FILE" | cut -d= -f2- || true)"
    if [ "$existing_state" = "complete" ] && is_ready "$existing_port"; then
      die "Already installed and healthy. Choose Update from the menu."
    fi
    log "An incomplete or stopped installation was detected. Attempting recovery with its existing configuration; no data will be deleted."
    repair_cmd
    return 0
  fi
  while [ $# -gt 0 ]; do
    case "$1" in
      --version) requested="$2"; shift 2;;
      --domain) domain="$2"; shift 2;;
      --email) email="$2"; shift 2;;
      --no-tls) no_tls=1; shift;;
      --port) port="$2"; shift 2;;
      *) die "Unknown install option: $1";;
    esac
  done
  if [ -t 0 ]; then
    [ -n "$domain" ] || read -r -p "Domain name (blank for local-only HTTP): " domain
    if [ -n "$domain" ]; then
      [[ "$domain" =~ ^[A-Za-z0-9.-]+$ ]] || die "Invalid domain."
      read -r -p "Enable HTTPS with Let's Encrypt? [Y/n] " tls_choice
      [[ "$tls_choice" =~ ^[Nn]$ ]] && no_tls=1
      if [ "$no_tls" -eq 0 ]; then
        read -r -p "Certificate contact email: " email
        [[ "$email" =~ ^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$ ]] || die "A valid email is required for TLS."
      fi
    fi
    read -r -p "Application port [3000]: " entered_port
    [ -z "$entered_port" ] || port="$entered_port"
    read -r -p "Initial administrator email: " admin_email
    [[ "$admin_email" =~ ^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$ ]] || die "A valid administrator email is required."
    [ -r /dev/tty ] || die "Interactive terminal is unavailable; run this command directly in a terminal."
    while true; do
      admin_pass=""
      IFS= read -r -s -p "Initial administrator password (8-128 characters; symbols allowed, no spaces): " admin_pass </dev/tty || die "Could not read the administrator password from the terminal."
      printf '\n' > /dev/tty
      valid_admin_password "$admin_pass" || { echo "Invalid password: use 8-128 characters with no spaces. Letters, numbers and symbols are allowed."; continue; }
      local confirm_pass=""
      IFS= read -r -s -p "Confirm administrator password: " confirm_pass </dev/tty || die "Could not read the password confirmation from the terminal."
      printf '\n' > /dev/tty
      if [ "$admin_pass" = "$confirm_pass" ]; then break; fi
      echo "Passwords do not match. Please confirm the same password again."
    done
  else
    [ -n "$domain" ] || true
    admin_email="admin@example.com"
    admin_pass="$(openssl rand -hex 24)"
  fi
  [[ "$port" =~ ^[0-9]+$ ]] && [ "$port" -ge 1 ] && [ "$port" -le 65535 ] || die "Port must be between 1 and 65535."
  if [ -n "$domain" ]; then [[ "$domain" =~ ^[A-Za-z0-9.-]+$ ]] || die "Invalid domain."; [ "$no_tls" -eq 1 ] || [ -n "$email" ] || die "TLS requires a certificate email."; fi
  install_prerequisites
  mkdir -p "$INSTALL_DIR" "$STATE_DIR"
  local tag image
  tag="$(resolve_release candidate "$requested")"
  image="$(image_for "$tag")"
  download_bundle "$tag"
  write_env "$image" "$tag" "$port" "$domain" "$no_tls" "$admin_email" "$email" "$admin_pass"
  compose config --quiet
  compose pull
  compose up -d
  wait_ready "$port" || die "Application did not become ready. Run: portfolio logs"
  configure_nginx "$domain" "$email" "$no_tls" "$port"
  set_install_state complete
  install_launcher
  log "Installed candidate $tag."
}

backup_cmd(){
  need_root
  [ -f "$ENV_FILE" ] || die "Not installed."
  local backup_dir="$STATE_DIR/backups" configured_image image output verified archive_name
  local pull_policy="never" backup_env=""
  mkdir -p "$backup_dir"
  chmod 700 "$backup_dir"
  configured_image="$(grep '^PORTFOLIO_IMAGE=' "$ENV_FILE" | cut -d= -f2-)"
  [ -n "$configured_image" ] || die "PORTFOLIO_IMAGE is missing from $ENV_FILE."
  # During update/downgrade, run the backup utility from the incoming, registry-published
  # application image. Legacy installations may point at a locally-built image such as
  # portfolio-app:latest, which must never be pulled from Docker Hub.
  image="${1:-$configured_image}"
  if [ -n "${1:-}" ]; then
    pull_policy="always"
  elif ! docker image inspect "$image" >/dev/null 2>&1; then
    if [[ "$image" == */* ]]; then
      pull_policy="always"
    else
      die "The legacy local image '$image' is not cached. No update was attempted. Use Diagnostics; do not delete volumes or .env."
    fi
  fi
  backup_env="$(mktemp "$STATE_DIR/.backup-env.XXXXXX")"
  cp "$ENV_FILE" "$backup_env"
  if grep -q '^PORTFOLIO_IMAGE=' "$backup_env"; then
    sed -i "s|^PORTFOLIO_IMAGE=.*|PORTFOLIO_IMAGE=$image|" "$backup_env"
  else
    printf 'PORTFOLIO_IMAGE=%s\n' "$image" >> "$backup_env"
  fi
  chmod 600 "$backup_env"
  # A temporary env file changes only the one-off backup task's image; the live
  # deployment .env and running containers remain untouched until backup verification.
  if ! output="$(compose_env "$backup_env" run --rm --no-deps --pull "$pull_policy" \
    -v "$backup_dir:/host-backups" -e BACKUP_DIR=/host-backups \
    -v "$INSTALL_DIR/scripts/backup.sh:/portfolio-backup.sh:ro" \
    -v "$INSTALL_DIR/scripts/restore-test.sh:/portfolio-restore-test.sh:ro" \
    --entrypoint /bin/bash app -lc '
      set -Eeuo pipefail
      backup_output="$(bash /portfolio-backup.sh)"
      printf "%s\\n" "$backup_output"
      if printf "%s\\n" "$backup_output" | grep -qx "PORTFOLIO_BACKUP_NOT_REQUIRED=1"; then
        printf "PORTFOLIO_BACKUP_VERIFIED=NONE\\n"
        exit 0
      fi
      latest="$(find /host-backups -maxdepth 1 -type f -name "portfolio-backup-*.tar.gz" -printf "%T@ %p\\n" | sort -nr | head -n1 | cut -d" " -f2-)"
      [ -n "$latest" ] || { echo "[backup] ERROR: archive was not created" >&2; exit 1; }
      bash /portfolio-restore-test.sh "$latest"
      printf "PORTFOLIO_BACKUP_VERIFIED=%s\\n" "$latest"
    ' 2>&1)"; then
    rm -f "$backup_env"
    printf '%s\\n' "$output" >&2
    die "Backup and restore verification failed. Update/downgrade was stopped; the current deployment was not changed."
  fi
  rm -f "$backup_env"
  printf '%s\\n' "$output"
  verified="$(printf '%s\\n' "$output" | sed -n 's/^PORTFOLIO_BACKUP_VERIFIED=//p' | tail -n 1)"
  [ -n "$verified" ] || die "Backup task exited without a verification marker."
  if [ "$verified" = "NONE" ]; then
    log "No initialized database or media files exist; no backup was necessary for this first-install recovery."
    return 0
  fi
  archive_name="$(basename "$verified")"
  [ -s "$backup_dir/$archive_name" ] || die "Verified backup was not found on the host."
  (cd "$backup_dir" && sha256sum -c "$archive_name.sha256") || die "Host-side backup checksum verification failed."
  log "Verified host backup: $backup_dir/$archive_name"
}
update_cmd(){
  need_root
  [ -f "$ENV_FILE" ] || die "Not installed."
  local old_image port tag new_image requested=""
  while [ $# -gt 0 ]; do case "$1" in --version) requested="$2"; shift 2;; *) die "Unknown update option: $1";; esac; done
  old_image="$(grep '^PORTFOLIO_IMAGE=' "$ENV_FILE" | cut -d= -f2-)"
  port="$(grep '^HOST_PORT=' "$ENV_FILE" | cut -d= -f2-)"
  tag="$(resolve_release candidate "$requested")"
  new_image="$(image_for "$tag")"
  [ "$new_image" != "$old_image" ] || { log "Already on latest candidate ($tag)."; return; }
  backup_cmd "$new_image"
  cp "$ENV_FILE" "$STATE_DIR/env.previous"
  cp "$INSTALL_DIR/docker-compose.yml" "$STATE_DIR/docker-compose.previous"
  download_bundle "$tag"
  sed -i "s|^PORTFOLIO_IMAGE=.*|PORTFOLIO_IMAGE=$new_image|" "$ENV_FILE"
  if grep -q '^PORTFOLIO_RELEASE=' "$ENV_FILE"; then sed -i "s|^PORTFOLIO_RELEASE=.*|PORTFOLIO_RELEASE=$tag|" "$ENV_FILE"; else printf 'PORTFOLIO_RELEASE=%s\n' "$tag" >> "$ENV_FILE"; fi
  if ! compose config --quiet || ! compose pull || ! compose up -d || ! wait_ready "$port"; then
    log "Update failed; restoring previous image and compose configuration."
    cp "$STATE_DIR/env.previous" "$ENV_FILE"
    cp "$STATE_DIR/docker-compose.previous" "$INSTALL_DIR/docker-compose.yml"
    compose up -d || true
    die "Update failed. Previous application image was restarted; inspect migration state before further action."
  fi
  set_install_state complete
  log "Updated successfully to $tag."
}


downgrade_cmd(){
  need_root
  [ -f "$ENV_FILE" ] || die "Not installed."
  local old_image port tag new_image
  old_image="$(grep '^PORTFOLIO_IMAGE=' "$ENV_FILE" | cut -d= -f2-)"
  port="$(grep '^HOST_PORT=' "$ENV_FILE" | cut -d= -f2-)"
  tag="$(resolve_release stable)"
  new_image="$(image_for "$tag")"
  [ "$new_image" != "$old_image" ] || { log "Already running the latest stable release ($tag)."; return; }
  log "A backup will be created before downgrading to stable $tag."
  backup_cmd "$new_image"
  cp "$ENV_FILE" "$STATE_DIR/env.previous"
  cp "$INSTALL_DIR/docker-compose.yml" "$STATE_DIR/docker-compose.previous"
  download_bundle "$tag" keep
  sed -i "s|^PORTFOLIO_IMAGE=.*|PORTFOLIO_IMAGE=$new_image|" "$ENV_FILE"
  if grep -q '^PORTFOLIO_RELEASE=' "$ENV_FILE"; then sed -i "s|^PORTFOLIO_RELEASE=.*|PORTFOLIO_RELEASE=$tag|" "$ENV_FILE"; else printf 'PORTFOLIO_RELEASE=%s\n' "$tag" >> "$ENV_FILE"; fi
  if ! compose config --quiet || ! compose pull || ! compose up -d || ! wait_ready "$port"; then
    cp "$STATE_DIR/env.previous" "$ENV_FILE"
    cp "$STATE_DIR/docker-compose.previous" "$INSTALL_DIR/docker-compose.yml"
    compose up -d || true
    die "Stable downgrade failed; previous image/config was restarted. Database migration compatibility must be checked."
  fi
  set_install_state complete
  log "Downgraded application image to stable $tag. A database backup is available; schema rollback is not automatic."
}
diagnostics_cmd(){
  need_root
  local stamp out tmp app_id redis_id port
  stamp="$(date -u +%Y%m%dT%H%M%SZ)"
  mkdir -p "$STATE_DIR/reports"
  out="$STATE_DIR/reports/portfolio-diagnostics-$stamp.tar.gz"
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' RETURN

  {
    echo "generated_at_utc=$stamp"
    echo "installer_version=$VERSION"
    echo "hostname=$(hostname)"
    echo "kernel=$(uname -a)"
    [ ! -r /etc/os-release ] || cat /etc/os-release
    echo
    echo "[disk]"
    df -h / /opt /var 2>&1
    echo
    echo "[memory]"
    free -h 2>&1
    echo
    echo "[ports]"
    ss -lntp 2>&1 || true
    echo
    echo "[versions]"
    docker --version 2>&1 || true
    docker compose version 2>&1 || true
    nginx -v 2>&1 || true
    certbot --version 2>&1 || true
  } > "$tmp/system.txt"

  if [ -f "$ENV_FILE" ]; then
    port="$(grep '^HOST_PORT=' "$ENV_FILE" | cut -d= -f2- || true)"
    echo "release=$(grep '^PORTFOLIO_RELEASE=' "$ENV_FILE" | cut -d= -f2- || true)" > "$tmp/release.txt"
    sed -E 's/^([^=]*(PASSWORD|SECRET|TOKEN|KEY)[^=]*)=.*/\1=[REDACTED]/I' "$ENV_FILE" > "$tmp/env-redacted.txt"
    [ -z "$port" ] || {
      curl -sS --max-time 8 "http://127.0.0.1:$port/api/healthz" > "$tmp/healthz.json" 2> "$tmp/healthz-error.txt" || true
      curl -sS --max-time 8 "http://127.0.0.1:$port/api/readyz" > "$tmp/readyz.json" 2> "$tmp/readyz-error.txt" || true
    }
    compose ps -a > "$tmp/containers.txt" 2>&1 || true
    compose images > "$tmp/images.txt" 2>&1 || true
    compose logs --no-color --tail=500 > "$tmp/container-logs.txt" 2>&1 || true
    if compose config --quiet > "$tmp/compose-validation.txt" 2>&1; then
      echo "compose_config_exit=0" >> "$tmp/compose-validation.txt"
    else
      rc=$?
      echo "compose_config_exit=$rc" >> "$tmp/compose-validation.txt"
    fi
    app_id="$(compose ps -q app 2>/dev/null || true)"
    redis_id="$(compose ps -q redis 2>/dev/null || true)"
    [ -z "$app_id" ] || docker inspect --format 'name={{.Name}} image={{.Config.Image}} status={{.State.Status}} health={{if .State.Health}}{{.State.Health.Status}}{{else}}not-configured{{end}} restarts={{.RestartCount}} exit={{.State.ExitCode}} oom={{.State.OOMKilled}}' "$app_id" > "$tmp/app-container-state.txt" 2>&1 || true
    [ -z "$redis_id" ] || docker inspect --format 'name={{.Name}} image={{.Config.Image}} status={{.State.Status}} health={{if .State.Health}}{{.State.Health.Status}}{{else}}not-configured{{end}} restarts={{.RestartCount}} exit={{.State.ExitCode}} oom={{.State.OOMKilled}}' "$redis_id" > "$tmp/redis-container-state.txt" 2>&1 || true
  else
    echo "No installed environment file found at $ENV_FILE" > "$tmp/install-state.txt"
  fi

  journalctl -u docker --no-pager -n 250 > "$tmp/docker-journal.txt" 2>&1 || true
  journalctl -u nginx --no-pager -n 150 > "$tmp/nginx-journal.txt" 2>&1 || true
  systemctl status docker nginx --no-pager > "$tmp/services-status.txt" 2>&1 || true
  nginx -t > "$tmp/nginx-validation.txt" 2>&1 || true
  tar -czf "$out" -C "$tmp" .
  chmod 600 "$out"
  sha256sum "$out" > "$out.sha256"
  log "Diagnostic bundle created: $out"
  log "SHA-256: $(cut -d' ' -f1 "$out.sha256")"
  log "Review the archive before sharing it; application logs may contain personal or operational data."
}
list_cmd(){
  local filter="${1:-all}" data
  case "$filter" in all|candidates|stable) ;; *) die "Usage: portfolio list [all|candidates|stable]";; esac
  data="$(curl -fsSL "https://api.github.com/repos/$REPO/releases?per_page=100")" || die "GitHub Releases API unavailable."
  printf '%s' "$data" | jq -r --arg filter "$filter" '.[] | select(.draft == false) | select($filter == "all" or ($filter == "candidates" and .prerelease == true) or ($filter == "stable" and .prerelease == false)) | [if .prerelease then "CANDIDATE" else "STABLE" end, .tag_name, (.published_at // "")] | @tsv'
}
status_cmd(){
  [ -f "$ENV_FILE" ] || die "Not installed."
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
  [ -f scripts/restore-test.sh ] || die "restore-test script missing"
  [ -f scripts/prerequisites.sh ] || die "prerequisites helper missing"
  bash -n scripts/prerequisites.sh
  bash scripts/prerequisites.sh --selftest
  valid_admin_password "Abc12345" || die "8-character admin password should be accepted"
  valid_admin_password "Abc1234!" || die "passwords containing symbols should be accepted"
  valid_admin_password "Abc1234@#_xyz" || die "strong passwords with common symbols should be accepted"
  valid_admin_password 'Abc$12345' && die "dollar expansion must be rejected in plain Compose env values"
  valid_admin_password "Abc 12345" && die "passwords containing spaces should be rejected"
  valid_admin_password "Abc1234" && die "7-character admin password should be rejected"
  valid_admin_password "$(printf 'A%.0s' {1..129})" && die "passwords over 128 characters should be rejected"
  declare -F repair_cmd >/dev/null || die "repair command must be defined"
  local original_env_file="$ENV_FILE" test_env
  test_env="$(mktemp)"
  printf 'PORTFOLIO_INSTALL_STATE=installing\n' > "$test_env"
  ENV_FILE="$test_env"
  set_install_state complete
  grep -qx 'PORTFOLIO_INSTALL_STATE=complete' "$test_env" || die "install state transition failed"
  ENV_FILE="$original_env_file"
  rm -f "$test_env"
  log "selftest: passed"
}
main(){
  local cmd="${1:-menu}"; shift || true
  case "$cmd" in
    menu) exec bash "$INSTALL_DIR/scripts/portfolio-tui.sh";;
    --version) echo "$VERSION";;
    --help|help|-h) help;;
    install) install_cmd "$@";;
    update) update_cmd "$@";;
    repair) repair_cmd;;
    downgrade) downgrade_cmd;;
    diagnostics) diagnostics_cmd;;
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
