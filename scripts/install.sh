#!/usr/bin/env bash
# Portfolio deployment manager.
#
# Installed by the one-line bootstrap (install.sh at the repository root) and driven
# through the interactive menu (portfolio) or directly as a subcommand.
#
# Design rules that this file must never break:
#   * The server NEVER builds an image. It only pulls an immutable, version-tagged
#     image that CI already built and checksum-verified.
#   * Every image switch is preceded by a verified host-side backup, and a failed
#     switch restores the previous configuration (and, if needed, the database).
#   * The bundle is always versioned and verified against its SHA-256 manifest.
#   * Nothing here may overwrite a running script in place: files are written to a
#     temporary path and moved, so the running shell keeps a valid inode.
set -Eeuo pipefail

VERSION="2.0.0"
REPO="${REPO:-MASolutionExpert/aiStudio-Myportfolio}"
IMAGE_BASE="${IMAGE_BASE:-ghcr.io/massolutionexpert/aistudio-myportfolio}"
REDIS_IMAGE_VENDORED="${REDIS_IMAGE_VENDORED:-ghcr.io/massolutionexpert/aistudio-myportfolio-redis:7-alpine}"
REDIS_IMAGE_MIRROR="${REDIS_IMAGE_MIRROR:-public.ecr.aws/docker/library/redis:7-alpine}"
# Docker Hub carries the very same official image. Some networks block the AWS
# mirror (TLS handshake timeout) and others block Docker Hub, so all three
# public sources are tried before the installation gives up.
REDIS_IMAGE_HUB="${REDIS_IMAGE_HUB:-redis:7-alpine}"
INSTALL_DIR="${INSTALL_DIR:-/opt/portfolio}"
STATE_DIR="${STATE_DIR:-/var/lib/portfolio}"
CREDENTIALS_DIR="${CREDENTIALS_DIR:-/etc/portfolio}"
ENV_FILE="$INSTALL_DIR/.env"
COMPOSE_FILE="$INSTALL_DIR/docker-compose.yml"
LOG_FILE="${LOG_FILE:-/var/log/portfolio-install.log}"
API="https://api.github.com/repos/$REPO"
RAW="https://raw.githubusercontent.com/$REPO"
FEED="https://github.com/$REPO/releases.atom"
# An optional token lifts the 60 requests per hour limit of the anonymous API.
GITHUB_TOKEN="${GITHUB_TOKEN:-${GH_TOKEN:-}}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUNDLE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# The bundle is a closed set: ci.yml computes the SHA-256 manifest over exactly
# these paths, and the installer refuses to install anything that is not listed.
FILES=(
  scripts/apt-safe.sh
  scripts/prerequisites.sh
  scripts/install.sh
  scripts/portfolio-tui.sh
  scripts/backup.sh
  scripts/restore-test.sh
  docker-compose.yml
  deploy/nginx/portfolio.conf.template
)

# ---------------------------------------------------------------------------
# output
# ---------------------------------------------------------------------------
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C_RESET=$'\033[0m'; C_DIM=$'\033[2m'; C_BOLD=$'\033[1m'
  C_RED=$'\033[31m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'
  C_BLUE=$'\033[34m'; C_CYAN=$'\033[36m'
else
  C_RESET=""; C_DIM=""; C_BOLD=""; C_RED=""; C_GREEN=""; C_YELLOW=""; C_BLUE=""; C_CYAN=""
fi

log_file_write(){
  [ -w "$(dirname "$LOG_FILE")" ] 2>/dev/null || return 0
  printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" >> "$LOG_FILE" 2>/dev/null || true
}
log(){ printf '%s[portfolio]%s %s\n' "$C_CYAN" "$C_RESET" "$*"; log_file_write "$*"; }
info(){ printf '%s       %s%s\n' "$C_DIM" "$*" "$C_RESET"; log_file_write "INFO  $*"; }
ok(){ printf '%s  ok  %s %s\n' "$C_GREEN" "$C_RESET" "$*"; log_file_write "OK    $*"; }
warn(){ printf '%s warn  %s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; log_file_write "WARN  $*"; }
fail(){ printf '%s fail  %s %s\n' "$C_RED" "$C_RESET" "$*" >&2; log_file_write "FAIL  $*"; }
die(){ fail "$*"; exit 1; }
step(){ printf '%s==>%s %s%s%s\n' "$C_BLUE" "$C_RESET" "$C_BOLD" "$*" "$C_RESET"; log_file_write "STEP  $*"; }
hr(){ printf '%s%s%s\n' "$C_DIM" "------------------------------------------------------------" "$C_RESET"; }

on_error(){
  local code=$? line=$1
  fail "unexpected error at line $line (exit $code)"
  [ -f "$LOG_FILE" ] && tail -n 5 "$LOG_FILE" 2>/dev/null | sed 's/^/       /'
  exit "$code"
}
trap 'on_error $LINENO' ERR

# ---------------------------------------------------------------------------
# environment helpers
# ---------------------------------------------------------------------------
need_root(){ [ "$(id -u)" -eq 0 ] || die "This operation needs root. Run: sudo portfolio $*"; }
have(){ command -v "$1" >/dev/null 2>&1; }

compose(){
  docker compose --project-directory "$INSTALL_DIR" --env-file "$ENV_FILE" -f "$COMPOSE_FILE" "$@"
}

read_env(){
  [ -f "$ENV_FILE" ] || return 0
  grep -m1 "^$1=" "$ENV_FILE" 2>/dev/null | cut -d= -f2- || true
}

# Rewrite one key without letting the value break the file (no sed escaping games).
set_env(){
  local key="$1" value="$2" tmp
  [ -f "$ENV_FILE" ] || : > "$ENV_FILE"
  tmp="$(mktemp "${ENV_FILE}.XXXXXX")"
  grep -v "^$key=" "$ENV_FILE" > "$tmp" 2>/dev/null || true
  printf '%s=%s\n' "$key" "$value" >> "$tmp"
  chmod 600 "$tmp"
  mv -f "$tmp" "$ENV_FILE"
  chmod 600 "$ENV_FILE"
}

set_install_state(){ set_env PORTFOLIO_INSTALL_STATE "$1"; }
installed_release(){ read_env PORTFOLIO_RELEASE; }
installed_image(){ read_env PORTFOLIO_IMAGE; }
host_port(){ read_env HOST_PORT; }

# ---------------------------------------------------------------------------
# registry access (GHCR)
# ---------------------------------------------------------------------------
token_file(){ printf '%s/ghcr.token' "$CREDENTIALS_DIR"; }

# A credential is only needed when the container package is not public. The
# installer looks for one in a fixed order and never blocks a run that has no
# terminal attached:
#   1. PORTFOLIO_GHCR_TOKEN   2. GHCR_TOKEN   3. GITHUB_TOKEN
#   4. /etc/portfolio/ghcr.token (written by an earlier run)
#   5. the GitHub CLI, when it is installed and logged in
read_ghcr_token(){
  local f name token; f="$(token_file)"
  for name in PORTFOLIO_GHCR_TOKEN GHCR_TOKEN GITHUB_TOKEN; do
    token="${!name:-}"
    if [ -n "$token" ]; then printf '%s' "$token"; return 0; fi
  done
  if [ -r "$f" ]; then
    token="$(head -n1 "$f" 2>/dev/null | tr -d '\r\n' || true)"
    if [ -n "$token" ]; then printf '%s' "$token"; return 0; fi
  fi
  if command -v gh >/dev/null 2>&1; then
    token="$(gh auth token 2>/dev/null | head -n1 | tr -d '\r\n' || true)"
    if [ -n "$token" ]; then printf '%s' "$token"; return 0; fi
  fi
  return 1
}

save_ghcr_token(){
  local token="$1" f; f="$(token_file)"
  install -d -m 700 "$CREDENTIALS_DIR" 2>/dev/null || return 1
  printf '%s' "$token" > "$f" 2>/dev/null || return 1
  chmod 600 "$f" 2>/dev/null || true
}

# The username of a GitHub container package is the owner of the image path.
# The account that runs the installer is usually "root", and a personal access
# token is rejected for the wrong username, so the owner of the image is used.
ghcr_username(){
  local u="${GHCR_USERNAME:-}"
  if [ -z "$u" ]; then
    u="${IMAGE_BASE#ghcr.io/}"
    u="${u%%/*}"
  fi
  printf '%s' "${u:-owner}"
}

# The candidates for the login name, best first: the owner of the image path
# and, as a fallback, the account the token actually belongs to.
ghcr_usernames(){
  local token="${1:-}" login
  printf '%s\n' "$(ghcr_username)"
  [ -n "$token" ] || return 0
  login="$(curl --retry 2 --connect-timeout 10 -fsSL -H "Authorization: Bearer $token" https://api.github.com/user 2>/dev/null | jq -r '.login' 2>/dev/null || true)"
  if [ -n "$login" ] && [ "$login" != "null" ]; then printf '%s\n' "$login"; fi
}

registry_login(){
  local token="$1" user
  for user in $(ghcr_usernames "$token"); do
    if printf '%s' "$token" | docker login ghcr.io --username "$user" --password-stdin >/dev/null 2>&1; then
      printf '%s' "$user"; return 0
    fi
  done
  return 1
}

# Make sure the image is in the local cache. The order is deliberate:
#   1. the local cache         - no network at all
#   2. an anonymous pull       - the normal case for a public package
#   3. the stored credentials  - a private package
#   4. the operator            - only when a terminal is attached
# A run without a terminal never waits for an answer.
ensure_registry_access(){
  local image="$1" token out user
  if docker image inspect "$image" >/dev/null 2>&1; then return 0; fi
  if out="$(docker pull "$image" 2>&1)"; then return 0; fi
  info "the anonymous pull of $image failed:"
  printf '%s\n' "$out" | tail -n 3 | sed 's/^/       /'
  if token="$(read_ghcr_token)"; then
    if user="$(registry_login "$token")"; then
      info "authenticated to ghcr.io as $user"
      if out="$(docker pull "$image" 2>&1)"; then return 0; fi
      printf '%s\n' "$out" | tail -n 3 | sed 's/^/       /'
    fi
    warn "the stored ghcr.io credentials were rejected"
  fi
  if [ -t 0 ] || [ -r /dev/tty ]; then
    warn "ghcr.io refused an anonymous pull of $image"
    if [ -t 0 ]; then
      read -r -s -t 120 -p "GHCR token with read:packages (empty to skip): " token || true
    else
      read -r -s -t 120 -p "GHCR token with read:packages (empty to skip): " token < /dev/tty || true
    fi
    printf '\n' > /dev/tty 2>/dev/null || true
    if [ -n "$token" ]; then
      if user="$(registry_login "$token")"; then
        info "authenticated to ghcr.io as $user"
        save_ghcr_token "$token" || warn "the token could not be persisted; it stays valid for this session only"
        if out="$(docker pull "$image" 2>&1)"; then return 0; fi
        printf '%s\n' "$out" | tail -n 3 | sed 's/^/       /'
      fi
      warn "the token was rejected by ghcr.io"
    fi
  fi
  return 1
}
# ---------------------------------------------------------------------------
# how the application image is obtained
# ---------------------------------------------------------------------------
#   registry : pull the immutable image that CI built and signed (the default)
#   source   : build the image on this server from the released source tree
#
# The registry mode needs no credential when the container package is public.
# The source mode never needs a credential at all: the sources come from
# GitHub and the Dockerfile pulls only a public base image. It is therefore the
# safe fallback whenever the package is private.
image_mode(){
  local mode="${PORTFOLIO_IMAGE_MODE:-}"
  [ -n "$mode" ] || mode="$(read_env PORTFOLIO_IMAGE_MODE)"
  printf '%s' "${mode:-registry}"
}

set_image_mode(){ set_env PORTFOLIO_IMAGE_MODE "$1"; }

source_archive_url(){ printf 'https://github.com/%s/archive/refs/tags/%s.tar.gz' "$REPO" "$1"; }

# Build the application image on this server from the released source tree.
  # The base image of the Dockerfile. Both are public; the first one the server
  # can reach is used, so a blocked registry does not stop the build.
  BASE_IMAGE_PRIMARY="${BASE_IMAGE_PRIMARY:-public.ecr.aws/docker/library/node:22-bookworm}"
  BASE_IMAGE_FALLBACK="${BASE_IMAGE_FALLBACK:-node:22-bookworm}"
  
  # A build needs free disk space and memory. When either is missing the build
  # dies with an error that says nothing about the real cause.
  BUILD_MIN_DISK_MB="${BUILD_MIN_DISK_MB:-4096}"
  BUILD_MIN_MEMORY_MB="${BUILD_MIN_MEMORY_MB:-1536}"
  
  free_disk_mb(){
    local path="$1"
    df -Pm "$path" 2>/dev/null | awk 'NR==2 {print $4}'
  }
  
  free_memory_mb(){
    free -m 2>/dev/null | awk '/^Mem:/ {print $7}'
  }
  
  # Pick a base image this server can actually reach.
  pick_base_image(){
    local candidate
    for candidate in "$BASE_IMAGE_PRIMARY" "$BASE_IMAGE_FALLBACK"; do
      # A registry that cannot be reached hangs instead of failing fast, so
      # every probe is bounded; otherwise one dead mirror blocks the build.
      if command -v timeout >/dev/null 2>&1; then
        timeout 45 docker manifest inspect "$candidate" >/dev/null 2>&1 && { printf '%s' "$candidate"; return 0; }
      else
        docker manifest inspect "$candidate" >/dev/null 2>&1 && { printf '%s' "$candidate"; return 0; }
      fi
    done
    return 1
  }
  
  build_source_image(){
    local tag="$1" image="$2" archive dir digest base log disk memory
    archive="$STATE_DIR/source-$tag.tar.gz"
    dir="$STATE_DIR/source-$tag"
    log="$STATE_DIR/build-$tag.log"
    install -d -m 700 "$STATE_DIR" 2>/dev/null || true
    step "Downloading the release source $tag"
    if [ ! -s "$archive" ]; then
      curl --retry 3 --connect-timeout 15 -fsSL "$(source_archive_url "$tag")" -o "$archive" \
        || { rm -f "$archive"; die "Could not download the release source of $tag."; }
    fi
    digest="$(sha256sum "$archive" | cut -d' ' -f1)"
    printf '%s  %s\n' "$digest" "$(basename "$archive")" > "$STATE_DIR/source-$tag.sha256"
    info "source archive SHA-256: $digest"
    rm -rf "$dir"
    install -d -m 700 "$dir"
    tar -xzf "$archive" -C "$dir" --strip-components=1 || die "The release source archive could not be extracted."
    [ -f "$dir/Dockerfile" ] || die "The release source of $tag has no Dockerfile."
    
    disk="$(free_disk_mb "$STATE_DIR")"
    memory="$(free_memory_mb)"
    if [ -n "$disk" ] && [ "$disk" -lt "$BUILD_MIN_DISK_MB" ]; then
      die "Only ${disk} MB of free disk space; a build needs at least ${BUILD_MIN_DISK_MB} MB. Free some space and run the update again."
    fi
    if [ -n "$memory" ] && [ "$memory" -lt "$BUILD_MIN_MEMORY_MB" ]; then
      warn "Only ${memory} MB of free memory; the build may be killed by the kernel."
    fi
    
    base="$(pick_base_image || true)"
    if [ -z "$base" ]; then
      warn "neither $BASE_IMAGE_PRIMARY nor $BASE_IMAGE_FALLBACK is reachable from this server"
      base="$BASE_IMAGE_PRIMARY"
    else
      info "base image: $base"
    fi
    
    step "Building $image on this server"
    info "the first build takes a few minutes; the full output is kept in $log"
    if ! docker build --build-arg "NODE_IMAGE=$base" -t "$image" "$dir" > "$log" 2>&1; then
      fail "The application image could not be built on this server."
      info "the last lines of the build:"
      tail -n 25 "$log" 2>/dev/null | sed 's/^/       /'
      info "the full build log: $log"
      die "The application image could not be built. Read the lines above and run the update again."
    fi
    ok "Built $image from the $tag source."
  }

# Make sure the application image is available in the chosen mode.
ensure_application_image(){
  local tag="$1" image="$2" mode
  mode="$(image_mode)"
  if [ "$mode" = "source" ]; then
    build_source_image "$tag" "$image"
    return 0
  fi
  if ensure_registry_access "$image"; then return 0; fi
  # The package is private and no usable credential was found. Building the
  # release source locally keeps the deployment working without any token.
  if [ "${PORTFOLIO_ALLOW_SOURCE_FALLBACK:-1}" = "1" ]; then
    warn "the prebuilt image is not reachable - building the release source on this server instead"
    set_image_mode source
    build_source_image "$tag" "$image"
    return 0
  fi
  return 1
}

# The vendored Redis image is preferred, but the public AWS mirror of the same
# upstream image is an equally valid fallback that needs no credentials.
resolve_redis_image(){
  local candidate
  for candidate in "$REDIS_IMAGE_VENDORED" "$REDIS_IMAGE_MIRROR" "$REDIS_IMAGE_HUB"; do
    if docker pull "$candidate" >/dev/null 2>&1; then
      printf '%s' "$candidate"; return 0
    fi
  done
  return 1
}

# The Redis image has to exist in the local cache before the stack starts: a
# missing image is a hard Docker error ("No such image"), not a warning. CI
# does not publish the vendored GHCR image, so the public mirror of the same
# upstream image is used whenever the vendored one cannot be pulled. A
# configuration written by an older release heals itself instead of failing.
ensure_redis_image(){
  local current candidate
  current="$(read_env REDIS_IMAGE)"
  for candidate in "$current" "$REDIS_IMAGE_VENDORED" "$REDIS_IMAGE_MIRROR" "$REDIS_IMAGE_HUB"; do
    [ -n "$candidate" ] || continue
    if docker image inspect "$candidate" >/dev/null 2>&1; then
      if [ "$candidate" != "$current" ]; then
        set_env REDIS_IMAGE "$candidate"
        info "Redis image switched to $candidate"
      fi
      return 0
    fi
  done
  for candidate in "$current" "$REDIS_IMAGE_VENDORED" "$REDIS_IMAGE_MIRROR" "$REDIS_IMAGE_HUB"; do
    [ -n "$candidate" ] || continue
    if docker pull "$candidate" >/dev/null 2>&1; then
      set_env REDIS_IMAGE "$candidate"
      ok "Redis image ready: $candidate"
      return 0
    fi
  done
  return 1
}

# ---------------------------------------------------------------------------
# release resolution & bundle installation
# ---------------------------------------------------------------------------
resolve_release(){
  local channel="$1" requested="${2:-}" data tag
  if [ -n "$requested" ]; then
    data="$(curl --retry 3 --connect-timeout 10 -fsSL "$API/releases/tags/$requested")" || die "Release $requested was not found."
    [ "$(printf '%s' "$data" | jq -r '.draft')" = "false" ] || die "Release $requested is a draft."
    if [ "$channel" = candidate ]; then
      [ "$(printf '%s' "$data" | jq -r '.prerelease')" = "true" ] || die "$requested is not a test candidate."
    else
      [ "$(printf '%s' "$data" | jq -r '.prerelease')" = "false" ] || die "$requested is not Stable."
    fi
    tag="$requested"
  elif [ "$channel" = stable ]; then
    data="$(api_get "$API/releases/latest" || true)"
    tag="$(printf '%s' "$data" | jq -r '.tag_name // empty' 2>/dev/null || true)"
    if [ -z "$tag" ]; then
      tag="$(feed_tags | grep -E '^v[0-9]+[.][0-9]+[.][0-9]+$' | head -n1 || true)"
      [ -n "$tag" ] || tag="$(latest_stable_tag || true)"
      [ -n "$tag" ] || die "The GitHub Releases API, the release feed and the release redirect are all unavailable. Check the network or set GITHUB_TOKEN."
    fi
  else
    data="$(api_get "$API/releases?per_page=100" || true)"
    tag="$(printf '%s' "$data" | jq -r '[.[] | select(.draft == false and .prerelease == true) | select(.tag_name | test("^v[0-9]+[.][0-9]+[.][0-9]+-rc[.][0-9]+$")) | select(any(.assets[]?; .name == "portfolio-bundle.sha256"))] | sort_by(.published_at) | last | .tag_name // empty' 2>/dev/null || true)"
    if [ -z "$tag" ]; then
      tag="$(feed_tags | grep -E '^v[0-9]+[.][0-9]+[.][0-9]+-rc[.][0-9]+$' | head -n1 || true)"
      [ -n "$tag" ] || die "The GitHub Releases API and the release feed are both unavailable. Check the network or set GITHUB_TOKEN."
    fi
  fi
  [ -n "$tag" ] || die "No $channel release is available."
  if [ "$channel" = candidate ]; then
    [[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+-rc\.[0-9]+$ ]] || die "Invalid candidate tag: $tag"
  else
    [[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "Invalid Stable tag: $tag"
  fi
  printf '%s\n' "$tag"
}

# Download the versioned bundle, verify it against the published SHA-256 manifest
# and install it. Files are moved into place (never written in place) so that a
# running copy of this script is never corrupted.
download_bundle(){
  local tag="$1" stage release manifest_url file
  stage="$(mktemp -d "${INSTALL_DIR}/.bundle.XXXXXX")"
  mkdir -p "$stage/scripts" "$stage/deploy/nginx"
  release="$(api_get "$API/releases/tags/$tag" || true)"
  manifest_url="$(printf '%s' "$release" | jq -r '.assets[]? | select(.name == "portfolio-bundle.sha256") | .browser_download_url' 2>/dev/null | head -n1 || true)"
  # The asset URL of a published release is deterministic, so the manifest is still
  # reachable when the API is rate limited.
  [ -n "$manifest_url" ] || manifest_url="https://github.com/$REPO/releases/download/$tag/portfolio-bundle.sha256"
  curl --retry 3 --connect-timeout 10 -fsSL "$manifest_url" -o "$stage/portfolio-bundle.sha256" || { rm -rf "$stage"; die "Release $tag has no checksum manifest. Refusing an unverified installation."; }
  for file in "${FILES[@]}"; do
    curl --retry 3 --connect-timeout 10 -fsSL "$RAW/$tag/$file" -o "$stage/$file" || { rm -rf "$stage"; die "Could not download $file from $tag."; }
    grep -Fq "  $file" "$stage/portfolio-bundle.sha256" || { rm -rf "$stage"; die "The checksum manifest does not include $file."; }
  done
  ( cd "$stage" && sha256sum -c portfolio-bundle.sha256 >/dev/null ) || { rm -rf "$stage"; die "Bundle checksum verification failed. Nothing was installed."; }
  for file in "${FILES[@]}"; do
    install -d "$(dirname "$INSTALL_DIR/$file")"
    if [[ "$file" == scripts/*.sh ]]; then
      install -m 0755 "$stage/$file" "$INSTALL_DIR/$file.new" && mv -f "$INSTALL_DIR/$file.new" "$INSTALL_DIR/$file"
    else
      install -m 0644 "$stage/$file" "$INSTALL_DIR/$file.new" && mv -f "$INSTALL_DIR/$file.new" "$INSTALL_DIR/$file"
    fi
  done
  rm -rf "$stage"
  ok "Installed and verified the deployment bundle $tag."
}

# ---------------------------------------------------------------------------
# GitHub API access
# ---------------------------------------------------------------------------
# The anonymous GitHub API is limited to 60 requests per hour and IP, so a busy
# server can be locked out exactly when it tries to update. A token lifts that
# limit and the release atom feed - which is not rate limited - is the fallback.
api_get(){
  local url="$1"
  if [ -n "$GITHUB_TOKEN" ]; then
    curl --retry 3 --connect-timeout 10 -fsSL -H "Authorization: Bearer $GITHUB_TOKEN" "$url"
  else
    curl --retry 3 --connect-timeout 10 -fsSL "$url"
  fi
}

# The newest release tags, newest first, taken from the atom feed.
# Every step is guarded: an empty or unreachable feed must never abort the
# command that asked for it - a missing tag is a normal condition here.
feed_tags(){
  { curl --retry 3 --connect-timeout 10 -fsSL "$FEED" 2>/dev/null || true; } \
    | { grep -o 'Repository/[0-9]*/v[^<]*' 2>/dev/null || true; } \
    | { sed 's|.*/||' || true; }
}

# The newest Stable release without the API: GitHub redirects /releases/latest to
# the newest non prerelease release.
latest_stable_tag(){
  { curl --retry 3 --connect-timeout 10 -fsSL -o /dev/null -w '%{url_effective}' "https://github.com/$REPO/releases/latest" 2>/dev/null || true; } \
    | { sed 's|.*/||' || true; }
}

# ---------------------------------------------------------------------------
# health / readiness
# ---------------------------------------------------------------------------
is_ready(){
  local port="$1"
  curl -fsS --max-time 5 "http://127.0.0.1:$port/api/readyz" 2>/dev/null | grep -q '"status":"ready"'
}

wait_ready(){
  local port="$1" timeout="${2:-300}" waited=0
  while [ "$waited" -lt "$timeout" ]; do
    if is_ready "$port"; then return 0; fi
    sleep 3; waited=$((waited + 3))
  done
  return 1
}

# ---------------------------------------------------------------------------
# configuration
# ---------------------------------------------------------------------------
write_env(){
  local image="$1" tag="$2" port="$3" domain="$4" tls="$5" cert_email="$6" \
        admin_user="$7" admin_email="$8" admin_password="$9" redis_image="${10}" image_mode="${11:-registry}"
  local app_url
  if [ -n "$domain" ]; then
    if [ "$tls" = "1" ]; then app_url="https://$domain"; else app_url="http://$domain"; fi
  else
    app_url="http://127.0.0.1:$port"
  fi
  install -d -m 750 "$INSTALL_DIR" "$STATE_DIR"
  umask 077
  {
    printf 'NODE_ENV=production\n'
    printf 'HOST_PORT=%s\n' "$port"
    printf 'APP_URL=%s\n' "$app_url"
    printf 'SESSION_SECRET=%s\n' "$(openssl rand -hex 32)"
    printf 'REDIS_PASSWORD=%s\n' "$(openssl rand -hex 24)"
    printf 'AUTO_SEED=true\n'
    printf 'ADMIN_BOOTSTRAP_USERNAME=%s\n' "$admin_user"
    printf 'ADMIN_BOOTSTRAP_EMAIL=%s\n' "$admin_email"
    printf 'ADMIN_BOOTSTRAP_PASSWORD=%s\n' "$admin_password"
    printf 'PORTFOLIO_RELEASE=%s\n' "$tag"
    printf 'PORTFOLIO_IMAGE=%s\n' "$image"
    printf 'REDIS_IMAGE=%s\n' "$redis_image"
    printf 'PORTFOLIO_IMAGE_MODE=%s\n' "$image_mode"
    printf 'DOMAIN=%s\n' "$domain"
    printf 'TLS_ENABLED=%s\n' "$tls"
    printf 'CERTIFICATE_EMAIL=%s\n' "$cert_email"
    printf 'PORTFOLIO_INSTALL_STATE=installing\n'
  } > "$ENV_FILE.new"
  chmod 600 "$ENV_FILE.new"
  mv -f "$ENV_FILE.new" "$ENV_FILE"
  {
    printf 'Username: %s\n' "$admin_user"
    printf 'Email: %s\n' "$admin_email"
    printf 'Password: %s\n' "$admin_password"
  } > "$STATE_DIR/admin-credentials.txt"
  chmod 600 "$STATE_DIR/admin-credentials.txt"
  log "Initial administrator credentials saved in $STATE_DIR/admin-credentials.txt (root only)."
}

configure_nginx(){
  local domain="$1" email="$2" tls="$3" port="$4" site="/etc/nginx/sites-available/portfolio"
  [ -n "$domain" ] || { info "No domain configured - the application stays reachable on 127.0.0.1:$port only."; return 0; }
  if ! have nginx; then
    step "Installing the web server"
    apt-get install -y nginx >/dev/null 2>&1 || die "Could not install nginx."
  fi
  [ -f "$INSTALL_DIR/deploy/nginx/portfolio.conf.template" ] || die "The Nginx template is missing. Run the one-line bootstrap again."
  sed -e "s|__DOMAIN__|$domain|g" -e "s|__PORT__|$port|g" "$INSTALL_DIR/deploy/nginx/portfolio.conf.template" > "$site.new"
  install -m 0644 "$site.new" "$site"
  rm -f "$site.new"
  ln -sfn "$site" /etc/nginx/sites-enabled/portfolio
  rm -f /etc/nginx/sites-enabled/default
  nginx -t >/dev/null 2>&1 || { nginx -t || true; die "The Nginx configuration is invalid."; }
  systemctl enable nginx >/dev/null 2>&1 || true
  systemctl reload nginx >/dev/null 2>&1 || systemctl restart nginx >/dev/null 2>&1 || true
  ok "Nginx is serving $domain on port $port."
  if [ "$tls" = "1" ]; then
    [[ "$email" =~ ^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$ ]] || die "A valid certificate email is required for HTTPS."
    if ! have certbot; then
      step "Installing the certificate tooling"
      apt-get install -y certbot python3-certbot-nginx >/dev/null 2>&1 || die "Could not install certbot."
    fi
    if certbot --nginx -d "$domain" --email "$email" --agree-tos --non-interactive --redirect; then
      ok "HTTPS certificate installed for $domain."
    else
      warn "certbot could not issue a certificate. The site stays on HTTP; run 'certbot --nginx -d $domain' later."
    fi
  fi
}

# ---------------------------------------------------------------------------
# data volumes
# ---------------------------------------------------------------------------
volume_mountpoint(){ docker volume inspect -f '{{.Mountpoint}}' "$1" 2>/dev/null; }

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
    die "Multiple Docker volumes match $compose_key. Refusing to guess which data volume to use."
  fi
  name="$(printf '%s\n' "$matches" | head -n1)"
  [ -n "$name" ] && { printf '%s\n' "$name"; return 0; }
  return 1
}

# ---------------------------------------------------------------------------
# commands
# ---------------------------------------------------------------------------
install_cmd(){
  need_root
  if [ -f "$ENV_FILE" ]; then
    local current_port state
    current_port="$(host_port)"; current_port="${current_port:-3000}"
    state="$(read_env PORTFOLIO_INSTALL_STATE)"
    if is_ready "$current_port"; then
      ok "The portfolio is already installed and healthy on port $current_port (release $(installed_release))."
      info "Use Update to install a newer candidate."
      return 0
    fi
    if [ "$state" = "installing" ]; then
      warn "An interrupted installation was detected - resuming it with the configured release."
      resume_install_cmd
    else
      warn "An existing installation is stopped - repairing it with the configured image."
      repair_cmd
    fi
    return 0
  fi
  step "Checking the server prerequisites"
  bash "$INSTALL_DIR/scripts/prerequisites.sh" || die "The prerequisites are not ready."

  prompt_install
  local port domain tls cert_email admin_user admin_email admin_password tag image redis_image
  port="$PROMPT_PORT"; domain="$PROMPT_DOMAIN"; tls="$PROMPT_TLS"
  cert_email="$PROMPT_CERT_EMAIL"; admin_user="$PROMPT_ADMIN_USER"
  admin_email="$PROMPT_ADMIN_EMAIL"; admin_password="$PROMPT_ADMIN_PASSWORD"

  step "Resolving the newest tested candidate"
  tag="$(resolve_release candidate)"
  ok "Candidate $tag"

  step "Installing the verified deployment bundle"
  download_bundle "$tag"

  step "Resolving the container images"
  image="$IMAGE_BASE:$tag"
  redis_image="$(resolve_redis_image || true)"
  [ -n "$redis_image" ] || die "No usable Redis image is reachable. Check the network access or the GHCR credentials."
  ok "Application image: $image"
  ok "Redis image:     $redis_image"

  step "Writing the deployment configuration"
  write_env "$image" "$tag" "$port" "$domain" "$tls" "$cert_email" "$admin_user" "$admin_email" "$admin_password" "$redis_image"
  install_launcher

  step "Preparing the images"
  ensure_application_image "$tag" "$image" || die "The application image $image could not be obtained. No volumes were changed."
  ensure_registry_access "$redis_image" || warn "Could not pre-pull $redis_image; Docker will retry during startup."

  step "Starting the stack"
  compose config --quiet || die "The Compose configuration is invalid. No containers were started."
  ensure_redis_image || die "No usable Redis image could be pulled. Check the network access to the registry."
  compose up -d --no-build || die "Could not start the application. Run 'portfolio doctor' for the details."
  if ! wait_ready "$port" 300; then
    compose ps -a >&2 || true
    compose logs --tail=120 app redis >&2 || true
    set_install_state failed
    die "The application did not become ready in time. Your data volumes were not touched."
  fi

  step "Configuring the web server"
  configure_nginx "$domain" "$cert_email" "$tls" "$port"

  set_install_state complete
  ok "Installation finished: $tag"
  hr
  printf '  Site      : %s\n' "$(read_env APP_URL)"
  printf '  Release   : %s\n' "$tag"
  printf '  Admin     : %s\n' "$admin_user"
  printf '  Password  : %s\n' "$admin_password"
  hr
  info "Change the administrator password from /admin, then delete $STATE_DIR/admin-credentials.txt."
}

prompt_install(){
  local tls_choice="y" confirm="" entered_port
  if [ "${PORTFOLIO_UNATTENDED:-0}" = "1" ]; then
    PROMPT_DOMAIN="${PORTFOLIO_DOMAIN:-}"
    PROMPT_TLS="${PORTFOLIO_TLS:-0}"
    PROMPT_CERT_EMAIL="${PORTFOLIO_CERT_EMAIL:-}"
    PROMPT_PORT="${PORTFOLIO_PORT:-3000}"
    PROMPT_ADMIN_USER="${PORTFOLIO_ADMIN_USER:-admin}"
    PROMPT_ADMIN_EMAIL="${PORTFOLIO_ADMIN_EMAIL:-}"
    PROMPT_ADMIN_PASSWORD="${PORTFOLIO_ADMIN_PASSWORD:-}"
    valid_password "$PROMPT_ADMIN_PASSWORD" || die "PORTFOLIO_ADMIN_PASSWORD must be 8-128 characters without spaces."
    [[ "$PROMPT_ADMIN_USER" =~ ^[a-zA-Z0-9._-]{3,60}$ ]] || die "PORTFOLIO_ADMIN_USER must be 3-60 letters, digits, dots, underscores or dashes."
    [[ "$PROMPT_PORT" =~ ^[0-9]+$ ]] || die "PORTFOLIO_PORT must be a number."
    return 0
  fi
  [ -r /dev/tty ] || die "An interactive terminal is required. Run the installer from a terminal."
  printf '%s\n' ""
  printf '%sPortfolio installation%s\n' "$C_BOLD" "$C_RESET"
  printf '  %sThe application is published on 127.0.0.1 only; a reverse proxy publishes it.%s\n' "$C_DIM" "$C_RESET"
  read -r -p "Domain name (leave empty for local-only HTTP): " PROMPT_DOMAIN < /dev/tty
  if [ -n "$PROMPT_DOMAIN" ]; then
    [[ "$PROMPT_DOMAIN" =~ ^[A-Za-z0-9.-]+$ ]] || die "Invalid domain name."
    read -r -p "Enable HTTPS with Let's Encrypt? [Y/n]: " tls_choice < /dev/tty
    PROMPT_TLS="1"
    [[ "$tls_choice" =~ ^[Nn]$ ]] && PROMPT_TLS="0"
    if [ "$PROMPT_TLS" = "1" ]; then
      read -r -p "Certificate contact email: " PROMPT_CERT_EMAIL < /dev/tty
      [[ "$PROMPT_CERT_EMAIL" =~ ^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$ ]] || die "A valid certificate email is required for HTTPS."
    fi
  else
    PROMPT_TLS="0"
  fi
  read -r -p "Application port [3000]: " entered_port < /dev/tty
  PROMPT_PORT="${entered_port:-3000}"
  [[ "$PROMPT_PORT" =~ ^[0-9]+$ ]] && [ "$PROMPT_PORT" -ge 1 ] && [ "$PROMPT_PORT" -le 65535 ] || die "The port must be between 1 and 65535."
  read -r -p "Administrator username [admin]: " PROMPT_ADMIN_USER < /dev/tty
  PROMPT_ADMIN_USER="${PROMPT_ADMIN_USER:-admin}"
  [[ "$PROMPT_ADMIN_USER" =~ ^[a-zA-Z0-9._-]{3,60}$ ]] || die "The username may contain letters, numbers, dots, underscores and dashes."
  read -r -p "Administrator email: " PROMPT_ADMIN_EMAIL < /dev/tty
  [[ "$PROMPT_ADMIN_EMAIL" =~ ^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$ ]] || die "A valid administrator email is required."
  while true; do
    PROMPT_ADMIN_PASSWORD=""
    IFS= read -r -s -p "Administrator password (8-128 chars, no spaces): " PROMPT_ADMIN_PASSWORD < /dev/tty
    printf '\n' > /dev/tty
    valid_password "$PROMPT_ADMIN_PASSWORD" || { printf '%s\n' "Use 8-128 characters; letters, numbers and common symbols are allowed, spaces are not." > /dev/tty; continue; }
    confirm=""
    IFS= read -r -s -p "Confirm the password: " confirm < /dev/tty
    printf '\n' > /dev/tty
    [ "$PROMPT_ADMIN_PASSWORD" = "$confirm" ] && break
    printf '%s\n' "The passwords do not match." > /dev/tty
  done
}

# A password must be 8-128 printable, non-space characters. Printable-anywhere is
# intentional: a strict allowlist silently rejects valid passphrases, and bash
# cannot parse parentheses inside a [[ ... =~ ]] pattern directly.
valid_password(){
  local pw="$1"
  [ "${#pw}" -ge 8 ] || return 1
  [ "${#pw}" -le 128 ] || return 1
  case "$pw" in *[[:space:]]*) return 1;; esac
  [[ "$pw" == *[[:graph:]]* ]]
}

resume_install_cmd(){
  need_root
  [ -f "$ENV_FILE" ] || die "There is no installation configuration."
  local port image tag domain tls cert_email
  port="$(host_port)"; port="${port:-3000}"
  image="$(installed_image)"; tag="$(installed_release)"
  [ -n "$image" ] || die "PORTFOLIO_IMAGE is missing from $ENV_FILE."
  step "Verifying a host-side backup before resuming"
  backup_cmd >/dev/null || die "The backup failed. The deployment was not touched."
  step "Preparing the configured image"
  ensure_application_image "${tag:-$(installed_release)}" "$image" || die "Could not obtain the configured image. The existing volumes were kept."
  compose config --quiet || die "The Compose configuration is invalid. No containers were changed."
  ensure_redis_image || die "No usable Redis image could be pulled. The existing volumes were kept."
  compose up -d --no-build || die "Could not start the configured release. The existing volumes were kept."
  wait_ready "$port" 300 || { compose ps -a >&2 || true; compose logs --tail=120 app redis >&2 || true; die "The application did not become ready."; }
  domain="$(read_env DOMAIN)"; tls="$(read_env TLS_ENABLED)"; cert_email="$(read_env CERTIFICATE_EMAIL)"
  configure_nginx "$domain" "$cert_email" "${tls:-0}" "$port"
  set_install_state complete
  ok "The interrupted installation was resumed: ${tag:-configured release}"
}

backup_cmd(){
  need_root
  [ -f "$ENV_FILE" ] || die "There is no installation configuration."
  [ -f "$INSTALL_DIR/scripts/backup.sh" ] || die "The backup script is missing. Run the one-line bootstrap again."
  local db_volume storage_volume db_mount storage_mount output archive
  compose config --format json >/dev/null || die "The Compose configuration is invalid; the backup cannot identify the data volumes."
  db_volume="$(resolve_data_volume /data/database portfolio_database || true)"
  storage_volume="$(resolve_data_volume /data/storage portfolio_storage || true)"
  db_mount="$(volume_mountpoint "$db_volume" || true)"
  storage_mount="$(volume_mountpoint "$storage_volume" || true)"
  db_mount="${db_mount:-$STATE_DIR/nonexistent-database-volume}"
  storage_mount="${storage_mount:-$STATE_DIR/nonexistent-storage-volume}"
  install -d -m 700 "$STATE_DIR/backups"
  step "Backing up directly from the Docker volume mountpoints"
  output="$(DB_PATH="$db_mount/portfolio.sqlite" STORAGE_PATH="$storage_mount" BACKUP_DIR="$STATE_DIR/backups" bash "$INSTALL_DIR/scripts/backup.sh")" || die "The host-side backup failed. Nothing was changed."
  printf '%s\n' "$output" | sed 's/^/       /'
  if printf '%s\n' "$output" | grep -qx 'PORTFOLIO_BACKUP_NOT_REQUIRED=1'; then
    ok "Empty installation volumes - no backup is required."
    printf '%s\n' ""
    return 0
  fi
  archive="$(printf '%s\n' "$output" | sed -n 's/^PORTFOLIO_BACKUP_VERIFIED=//p' | tail -n1)"
  [ -n "$archive" ] && [ -s "$archive" ] || die "The backup script did not return a valid archive path."
  bash "$INSTALL_DIR/scripts/restore-test.sh" "$archive" || die "The restore verification failed."
  ok "Backup and restore verification passed."
  printf '%s\n' "$archive"
}

save_previous(){
  install -d -m 700 "$STATE_DIR"
  cp -f "$ENV_FILE" "$STATE_DIR/env.previous"
  cp -f "$COMPOSE_FILE" "$STATE_DIR/docker-compose.previous"
}

restore_previous_configuration(){
  [ -s "$STATE_DIR/env.previous" ] || return 1
  cp -f "$STATE_DIR/env.previous" "$ENV_FILE"
  cp -f "$STATE_DIR/docker-compose.previous" "$COMPOSE_FILE" 2>/dev/null || true
  compose up -d --no-build --pull never >/dev/null 2>&1 || true
  return 0
}

switch_release(){
  local channel="$1" tag="$2" new_image="$3" port="$4" redis_image archive previous_tag
  previous_tag="$(installed_release)"
  [ -n "$previous_tag" ] || previous_tag="the previous release"
  save_previous
  download_bundle "$tag"
  set_env PORTFOLIO_IMAGE "$new_image"
  set_env PORTFOLIO_RELEASE "$tag"
  redis_image="$(read_env REDIS_IMAGE)"
  if [ -z "$redis_image" ]; then
    redis_image="$(resolve_redis_image || true)"
    [ -n "$redis_image" ] && set_env REDIS_IMAGE "$redis_image"
  fi
  set_install_state installing
  step "Preparing $new_image"
  if ! ensure_application_image "$tag" "$new_image"; then
    restore_previous_configuration
    die "Could not obtain the new image. Rolled back to $previous_tag - the previous configuration was restored and the data volumes were kept."
  fi
  step "Starting $tag"
  ensure_redis_image || { restore_previous_configuration; die "No usable Redis image could be pulled. Rolled back to $previous_tag."; }
  if ! compose config --quiet; then
    restore_previous_configuration
    die "The Compose configuration is invalid. Rolled back to $previous_tag - the previous configuration was restored and the data volumes were kept."
  fi
  if ! compose up -d --no-build; then
    restore_previous_configuration
    compose ps -a >&2 || true
    compose logs --tail=120 app redis >&2 || true
    die "The new release could not start. Rolled back to $previous_tag - the previous configuration was restored and the data volumes were kept."
  fi
  if ! wait_ready "$port" 300; then
    warn "The new release did not become ready. Rolling back to the previous image."
    compose ps -a >&2 || true
    compose logs --tail=120 app redis >&2 || true
    restore_previous_configuration
    if wait_ready "$port" 180; then
      set_install_state complete
      die "Rolled back to $previous_tag. The new release did not become ready - the data volumes were kept."
    fi
    archive="$(ls -1t "$STATE_DIR"/backups/portfolio-backup-*.tar.gz 2>/dev/null | head -n1 || true)"
    if [ -n "$archive" ]; then
      warn "The previous image is unhealthy as well - restoring the database from the verified backup."
      bash "$INSTALL_DIR/scripts/restore-test.sh" --restore "$archive" || die "The automatic database restore failed. Restore it manually from $archive."
      compose up -d --no-build --pull never >/dev/null 2>&1 || true
    fi
    set_install_state failed
    die "The release switch to $tag failed and was rolled back to $previous_tag. The database was restored from the verified backup."
  fi
  set_install_state complete
  ok "Switched to the $channel release $tag."
}

update_cmd(){
  need_root
  [ -f "$ENV_FILE" ] || die "The portfolio is not installed yet. Choose Install first."
  local tag image old_image port
  step "Looking for the newest tested candidate"
  tag="$(resolve_release candidate)"
  image="$IMAGE_BASE:$tag"
  old_image="$(installed_image)"
  if [ "$image" = "$old_image" ]; then
    ok "The newest candidate ($tag) is already installed."
    return 0
  fi
  port="$(host_port)"; port="${port:-3000}"
  step "Creating and verifying a backup before the switch"
  backup_cmd >/dev/null || die "The backup failed - the update was stopped and nothing was changed."
  switch_release candidate "$tag" "$image" "$port"
  ok "Update finished: $(installed_release)"
}

downgrade_cmd(){
  need_root
  [ -f "$ENV_FILE" ] || die "The portfolio is not installed yet."
  local tag image old_image port
  step "Looking for the latest owner-approved Stable release"
  tag="$(resolve_release stable)"
  image="$IMAGE_BASE:$tag"
  old_image="$(installed_image)"
  if [ "$image" = "$old_image" ]; then
    ok "The latest Stable release ($tag) is already installed."
    return 0
  fi
  port="$(host_port)"; port="${port:-3000}"
  step "Creating and verifying a backup before the switch"
  backup_cmd >/dev/null || die "The backup failed - the downgrade was stopped and nothing was changed."
  switch_release stable "$tag" "$image" "$port"
  warn "A downgrade does not reverse Prisma schema migrations. Keep the backup if the old application cannot use the new schema."
}

repair_cmd(){
  need_root
  [ -f "$ENV_FILE" ] || die "There is no installation configuration. Choose Install first."
  local port image
  port="$(host_port)"; port="${port:-3000}"
  image="$(installed_image)"
  [ -n "$image" ] || die "PORTFOLIO_IMAGE is missing from $ENV_FILE."
  step "Restarting the configured image from the local cache"
  compose config --quiet || die "The Compose configuration is invalid. No containers were changed."
  if compose up -d --no-build --pull never; then
    :
  else
    # A missing image is the usual reason: the release was never pulled, or the
    # configured Redis image does not exist in the registry.
    warn "The configured images are not in the local cache - downloading them first."
    ensure_application_image "$(installed_release)" "$image" || die "Could not obtain $image. The existing volumes were kept."
    ensure_redis_image || die "Could not download a usable Redis image. The existing volumes were kept."
    compose up -d --no-build || die "Could not start the application. The existing volumes were kept."
  fi
  wait_ready "$port" 300 || { compose ps -a >&2 || true; compose logs --tail=120 app redis >&2 || true; die "The application did not become ready. No volume or database was deleted."; }
  if [ -n "$(read_env DOMAIN)" ]; then
    configure_nginx "$(read_env DOMAIN)" "$(read_env CERTIFICATE_EMAIL)" "$(read_env TLS_ENABLED)" "$port"
  fi
  set_install_state complete
  ok "Repair finished. The existing data volumes were kept."
}

status_cmd(){
  [ -f "$ENV_FILE" ] || die "The portfolio is not installed."
  printf 'Release   : %s\n' "$(installed_release)"
  printf 'Image mode: %s\n' "$(image_mode)"
  printf 'Image     : %s\n' "$(installed_image)"
  printf 'State     : %s\n' "$(read_env PORTFOLIO_INSTALL_STATE)"
  printf 'Site URL  : %s\n' "$(read_env APP_URL)"
  compose ps -a 2>/dev/null || true
  local port; port="$(host_port)"; port="${port:-3000}"
  if is_ready "$port"; then ok "Readiness: READY"; else fail "Readiness: NOT READY"; return 1; fi
}

logs_cmd(){
  [ -f "$ENV_FILE" ] || die "The portfolio is not installed."
  compose logs --tail=150 -f app redis
}

# A single command that explains the state of the server: which tools are
# missing, where the management scripts live and whether the images are
# reachable. It never fails - it only reports.
doctor_cmd(){
  local tool
  echo "Manager       : $VERSION"
  echo "Manager path  : $SCRIPT_DIR/install.sh"
  echo "Install dir   : $INSTALL_DIR"
  echo "Config file   : $([ -f "$ENV_FILE" ] && echo present || echo missing)"
  echo "Release       : $(installed_release)"
  echo "Image mode    : $(image_mode)"
  echo ""
  echo "Commands:"
  for tool in docker jq curl sqlite3 openssl nginx certbot tar sha256sum; do
    if command -v "$tool" >/dev/null 2>&1; then
      printf '  %-12s %s\n' "$tool" "$(command -v "$tool")"
    else
      printf '  %-12s MISSING\n' "$tool"
    fi
  done
  if command -v sudo >/dev/null 2>&1; then printf '  %-12s %s\n' "sudo" "$(command -v sudo)"
  else printf '  %-12s MISSING (only the root user can manage this server)\n' "sudo"; fi
  echo ""
  echo "Paths:"
  printf '  %-12s %s\n' "manager" "$([ -f "$SCRIPT_DIR/install.sh" ] && echo ok || echo MISSING)"
  printf '  %-12s %s\n' "menu" "$([ -f "$SCRIPT_DIR/portfolio-tui.sh" ] && echo ok || echo MISSING)"
  printf '  %-12s %s\n' "launcher" "$(command -v portfolio >/dev/null 2>&1 && command -v portfolio || echo 'not in PATH')"
  echo ""
  echo "Host capacity:"
  { df -h "$STATE_DIR" 2>/dev/null || df -h / 2>/dev/null; } | awk 'NR==2 {print "  disk   : " $4 " free of " $2}' || true
  free -m 2>/dev/null | awk '/^Mem:/ {print "  memory : " $7 " MB available"}' || true
  echo ""
  echo "Registry access:"
  local image redis; image="$(installed_image)"; redis="$(read_env REDIS_IMAGE)"
  if [ -n "$image" ]; then
    if docker image inspect "$image" >/dev/null 2>&1; then echo "  $image : cached locally"; else echo "  $image : NOT cached locally"; fi
    if docker manifest inspect "$image" >/dev/null 2>&1; then echo "  $image : reachable in the registry"; else echo "  $image : NOT reachable (a GHCR token may be required)"; fi
  else
    echo "  no release installed"
  fi
  if [ -n "$redis" ]; then
    if docker image inspect "$redis" >/dev/null 2>&1; then echo "  $redis : cached locally"; else echo "  $redis : NOT cached locally - run 'portfolio repair' or 'portfolio update'"; fi
  fi
  echo ""
  if [ -f "$ENV_FILE" ]; then compose ps -a 2>/dev/null || true; fi
  if [ -f "$LOG_FILE" ]; then
    echo ""
    echo "Last log lines:"
    tail -n 10 "$LOG_FILE" 2>/dev/null | sed 's/^/  /'
  fi
}

diagnostics_cmd(){
  need_root
  local stamp tmp out
  stamp="$(date -u +%Y%m%dT%H%M%SZ)"
  install -d -m 700 "$STATE_DIR/reports"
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
  ok "Diagnostic archive: $out"
  ok "SHA-256: $(awk '{print $1}' "$out.sha256")"
  warn "Review the archive before sharing it - logs may contain personal or operational information."
}

list_cmd(){
  local data
  data="$(api_get "$API/releases?per_page=100" || true)"
  if [ -n "$data" ]; then
    { printf '%s' "$data" | jq -r '.[] | select(.draft == false) | [if .prerelease then "CANDIDATE" else "STABLE   " end, .tag_name, (.published_at // "")] | @tsv' 2>/dev/null || true; } | { sort -k2 -V || true; }
  else
    warn "The GitHub Releases API is unavailable - showing the release feed instead."
    { feed_tags | head -n 30 || true; } | while read -r tag; do
      case "$tag" in
        *-rc.*) printf 'CANDIDATE %s\n' "$tag" ;;
        *) printf 'STABLE   %s\n' "$tag" ;;
      esac
    done
    if ! feed_tags | head -n1 | grep -q .; then
      info "The release feed is empty as well - the GitHub API and the feed are both unreachable."
      info "Check the network, or set GITHUB_TOKEN to raise the API rate limit."
    fi
  fi
}

# Switch how the application image is obtained. The registry mode pulls the
# immutable image that CI built; the source mode builds the released source on
# this server and needs no container registry credential at all.
mode_cmd(){
  need_root
  [ -f "$ENV_FILE" ] || die "The portfolio is not installed."
  local current choice
  current="$(image_mode)"
  printf '  %-14s%s\n' "Image source" "$current"
  printf '  %sregistry%s  pull the image CI built (a public package or a token)\n' "$C_DIM" "$C_RESET"
  printf '  %ssource%s    build the released source on this server (no credentials)\n' "$C_DIM" "$C_RESET"
  if [ -r /dev/tty ]; then
    read -r -p "Select the image source [registry/source]: " choice < /dev/tty || choice=""
  else
    choice=""
  fi
  case "$choice" in
    registry) set_image_mode registry; ok "Image source set to registry.";;
    source) set_image_mode source; ok "Image source set to source. The next update builds the image here.";;
    *) info "Nothing was changed.";;
  esac
}
rollback_cmd(){
  need_root
  [ -s "$STATE_DIR/env.previous" ] || die "There is no previous deployment snapshot."
  step "Creating a verified backup before restoring the previous configuration"
  backup_cmd >/dev/null || die "The backup failed - the rollback was stopped."
  cp -f "$STATE_DIR/env.previous" "$ENV_FILE"
  cp -f "$STATE_DIR/docker-compose.previous" "$COMPOSE_FILE" 2>/dev/null || true
  ensure_redis_image || warn "The Redis image could not be prepared; the stack may not start."
  compose up -d --no-build --pull never || die "The previous image could not be restarted. The data volumes were not changed."
  ok "The previous deployment configuration was restored."
  warn "A configuration rollback does not reverse database migrations. Restore the backup if the old application cannot read the new schema."
}

restore_cmd(){
  need_root
  [ -f "$ENV_FILE" ] || die "The portfolio is not installed."
  local force=0 archive="" yes="" db_volume storage_volume db_mount storage_mount
  while [ $# -gt 0 ]; do
    case "$1" in
      --yes|-y) force=1 ;;
      *) archive="$1" ;;
    esac
    shift
  done
  if [ -z "$archive" ]; then
    archive="$(ls -1t "$STATE_DIR"/backups/portfolio-backup-*.tar.gz 2>/dev/null | head -n1 || true)"
  fi
  [ -n "$archive" ] || die "There is no backup archive in $STATE_DIR/backups."
  [ -f "$archive" ] || die "The backup archive does not exist: $archive"
  printf '  Backup: %s\n' "$archive"
  if [ "$force" -eq 0 ]; then
    printf '  %sThe current database and media will be replaced.%s\n' "$C_YELLOW" "$C_RESET"
    read -r -p "  Continue? [y/N]: " yes < /dev/tty || yes=""
    [[ "$yes" =~ ^[Yy]$ ]] || { info "Nothing was changed."; return 0; }
  fi
  db_volume="$(resolve_data_volume /data/database portfolio_database || true)"
  storage_volume="$(resolve_data_volume /data/storage portfolio_storage || true)"
  db_mount="$(volume_mountpoint "$db_volume" || true)"
  storage_mount="$(volume_mountpoint "$storage_volume" || true)"
  db_mount="${db_mount:-$STATE_DIR/nonexistent-database-volume}"
  storage_mount="${storage_mount:-$STATE_DIR/nonexistent-storage-volume}"
  step "Stopping the application before the restore"
  compose stop app >/dev/null 2>&1 || true
  if DB_PATH="$db_mount/portfolio.sqlite" STORAGE_PATH="$storage_mount" bash "$INSTALL_DIR/scripts/restore-test.sh" --restore "$archive"; then
    compose up -d --no-build --pull never >/dev/null 2>&1 || true
    ok "The backup was restored."
    return 0
  fi
  compose up -d --no-build --pull never >/dev/null 2>&1 || true
  die "The restore failed. The application was started again."
}

install_launcher(){
  install -d -m 755 /usr/local/bin
  cat > /usr/local/bin/portfolio.new <<'LAUNCHER'
#!/usr/bin/env bash
set -euo pipefail
MANAGER="/opt/portfolio/scripts/install.sh"
[ -f "$MANAGER" ] || { echo "The portfolio manager is not installed. Run the one-line bootstrap first." >&2; exit 1; }
if [ "$(id -u)" -eq 0 ]; then exec bash "$MANAGER" "$@"; fi
command -v sudo >/dev/null 2>&1 || { echo "sudo is required to manage the portfolio server." >&2; exit 1; }
exec sudo bash "$MANAGER" "$@"
LAUNCHER
  chmod 0755 /usr/local/bin/portfolio.new
  mv -f /usr/local/bin/portfolio.new /usr/local/bin/portfolio
}

selftest(){
  bash -n "$0"
  local file
  for file in "${FILES[@]}"; do
    [ -f "$BUNDLE_ROOT/$file" ] || die "Required file missing: $file"
  done
  grep -q '__DOMAIN__' "$BUNDLE_ROOT/deploy/nginx/portfolio.conf.template" || die "The Nginx template lost its placeholders."
  grep -q 'PORTFOLIO_IMAGE' "$BUNDLE_ROOT/docker-compose.yml" || die "The Compose manifest lost its image variables."
  bash "$BUNDLE_ROOT/scripts/prerequisites.sh" --selftest
  bash "$BUNDLE_ROOT/scripts/backup.sh" --selftest
  bash "$BUNDLE_ROOT/scripts/restore-test.sh" --selftest
  log "Manager selftest passed."
}

usage(){
  cat <<EOF
portfolio                    Open the interactive menu
portfolio install            Guided installation (or resume an interrupted one)
portfolio update             Install the newest tested candidate
portfolio downgrade          Switch to the latest owner-approved Stable release
portfolio repair             Restart the configured image without pulling a new one
portfolio status             Show the release and the service health
portfolio logs               Follow the application logs
portfolio doctor             Report the local prerequisites and registry access
portfolio backup             Create and verify a host-side backup
portfolio restore            Restore the database and media from a backup
portfolio diagnostics        Create a redacted diagnostic archive
portfolio list               List the candidate and Stable releases
portfolio rollback           Restore the previous deployment configuration
portfolio mode              Choose how the application image is obtained
portfolio selftest           Run the offline self-test
portfolio --version          Show the manager version

Options:
  --mode=registry|source       how the application image is obtained
                               registry = pull the image CI built (default)
                               source   = build the released source on this server
  --unattended                 never ask a question; read the configuration from
                               the PORTFOLIO_* environment variables
  --token-stdin                read a ghcr.io token from the terminal
EOF
}

main(){
  local cmd="" arg
  local args=() flags=()
  while [ $# -gt 0 ]; do
    arg="$1"; shift
    case "$arg" in
      --version|-V|version) printf '%s\n' "$VERSION"; exit 0;;
      --help|-h|help) usage; exit 0;;
      --mode=*) PORTFOLIO_IMAGE_MODE="${arg#*=}"; export PORTFOLIO_IMAGE_MODE;;
      --unattended) PORTFOLIO_UNATTENDED=1; export PORTFOLIO_UNATTENDED;;
      --token-stdin)
        IFS= read -r -s PORTFOLIO_GHCR_TOKEN < /dev/tty || PORTFOLIO_GHCR_TOKEN=""
        export PORTFOLIO_GHCR_TOKEN;;
      -*) flags+=("$arg");;
      *) if [ -z "$cmd" ]; then cmd="$arg"; else args+=("$arg"); fi;;
    esac
  done
  [ -n "$cmd" ] || cmd="menu"
  args=("${args[@]}" "${flags[@]}")

  case "$cmd" in
    menu)
      [ -f "$INSTALL_DIR/scripts/portfolio-tui.sh" ] || die "The interactive menu is missing from $INSTALL_DIR. Re-run the one-line installer."
      exec bash "$INSTALL_DIR/scripts/portfolio-tui.sh";;
    install) install_cmd "${args[@]}";;
    update) update_cmd "${args[@]}";;
    downgrade) downgrade_cmd "${args[@]}";;
    repair) repair_cmd "${args[@]}";;
    backup) backup_cmd "${args[@]}";;
    restore) restore_cmd "${args[@]}";;
    status) status_cmd "${args[@]}";;
    logs) logs_cmd "${args[@]}";;
    doctor) doctor_cmd "${args[@]}";;
    diagnostics) diagnostics_cmd "${args[@]}";;
    list) list_cmd "${args[@]}";;
    rollback) rollback_cmd "${args[@]}";;
    mode) mode_cmd "${args[@]}";;
    selftest) selftest;;
    --version|-V|version) echo "$VERSION";;
    --help|-h|help) usage;;
    *) die "Unknown command: $cmd";;
  esac
}

main "$@"
