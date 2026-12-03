#!/usr/bin/env bash
# lib/deploy.sh — configuration, source, image plan, start, health.
#
# The whole application lifecycle lives here so that the CLI (ubuntu.sh) stays a thin
# dispatcher and the menu (lib/menu.sh) has nothing but UI code.

APP_CONTAINER="portfolio-app-1"
IMAGE_TAG_DEFAULT="latest"

# ------------------------------------------------------------- config -------
config_get() { # config_get KEY DEFAULT  (from $ENV_FILE)
  local key="$1" def="${2:-}" v=""
  if [ -r "${ENV_FILE:-/nonexistent}" ]; then
    v="$(grep -E "^${key}=" "$ENV_FILE" 2>/dev/null | tail -n1 | cut -d= -f2-)"
  fi
  printf '%s' "${v:-$def}"
}

config_set() { # config_set KEY VALUE  — creates .env from .env.example, keeps 0600
  local key="$1" value="$2" tmp
  [ -f "$ENV_FILE" ] || { [ -f "$INSTALL_DIR/.env.example" ] && run_as_root cp "$INSTALL_DIR/.env.example" "$ENV_FILE"; }
  [ -f "$ENV_FILE" ] || run_as_root touch "$ENV_FILE"
  tmp="$(mktemp)"
  if [ -f "$ENV_FILE" ]; then grep -v "^${key}=" "$ENV_FILE" >"$tmp" 2>/dev/null || : >"$tmp"; fi
  printf '%s=%s\n' "$key" "$value" >>"$tmp"
  run_as_root cp "$tmp" "$ENV_FILE"
  run_as_root chmod 600 "$ENV_FILE"
  run_as_root chown root:root "$ENV_FILE" 2>/dev/null || true
  rm -f "$tmp"
}

rand_secret() { openssl rand -hex 32 2>/dev/null || head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n'; }

ensure_secrets() {
  local changed=0
  [ -n "$(config_get SESSION_SECRET "")" ] || { config_set SESSION_SECRET "$(rand_secret)"; changed=1; ok "Generated SESSION_SECRET."; }
  [ -n "$(config_get REDIS_PASSWORD "")" ] || { config_set REDIS_PASSWORD "$(rand_secret)"; changed=1; ok "Generated REDIS_PASSWORD."; }
  [ "$changed" -eq 0 ] && info "Host secrets already present in $ENV_FILE."
  return 0
}

# --------------------------------------------------------------- image ------
image_plan() {
  # Echo "<mode> <app-image> <redis-image> <node-image>"; MODE: registry | build.
  local slug tag app redis node
  slug="$(repo_slug)"
  tag="$(config_get IMAGE_TAG "$IMAGE_TAG_DEFAULT")"
  app="ghcr.io/${slug}:${tag}"
  redis="ghcr.io/${slug}-redis:7-alpine"
  node="ghcr.io/${slug}-base/node:22-bookworm"
  printf '%s\n' "registry $app $redis $node"
}

repo_slug() {
  local slug
  slug="$( cd "$INSTALL_DIR" 2>/dev/null && git config --get remote.origin.url 2>/dev/null || true )"
  slug="${slug#*github.com[:/]}"; slug="${slug%.git}"
  [ -n "$slug" ] || slug="massolutionexpert/aistudio-myportfolio"
  printf '%s' "$(printf '%s' "$slug" | tr '[:upper:]' '[:lower:]')"
}

# Returns 0 and sets PLAN_MODE/PLAN_APP/PLAN_REDIS/PLAN_NODE on success.
resolve_images() {
  local plan mode app redis node token
  read -r mode app redis node <<<"$(image_plan)"
  PLAN_APP=""; PLAN_REDIS=""; PLAN_NODE=""; PLAN_MODE=""
  token="$(token_load || true)"
  [ -n "$token" ] || token_ask || return 1
  docker_login_ghcr || return 1

  if pull_image "$app"; then
    pull_image "$redis" || redis="$REDIS_ECR"
    pull_image "$node" >/dev/null 2>&1 || true
    PLAN_MODE=registry; PLAN_APP="$app"; PLAN_REDIS="$redis"; PLAN_NODE="$node"
  else
    warn "The prebuilt image is not available; the image will be built on this server."
    info "Base image: $node (from ghcr.io) or public.ecr.aws if that fails."
    if ! pull_image "$redis"; then
      pull_image "$REDIS_ECR" || { err "No Redis image can be obtained."; return 1; }
      redis="$REDIS_ECR"
    fi
    pull_image "$node" || node="$NODE_ECR"
    PLAN_MODE=build; PLAN_APP="portfolio-app:${IMAGE_TAG_DEFAULT}"
    PLAN_REDIS="$redis"; PLAN_NODE="$node"
  fi
  config_set PORTFOLIO_IMAGE "$PLAN_APP"
  config_set REDIS_IMAGE "$PLAN_REDIS"
  config_set NODE_IMAGE "$PLAN_NODE"
  config_set MODE "$PLAN_MODE"
  ok "Plan: mode=$PLAN_MODE app=$PLAN_APP redis=$PLAN_REDIS"
  return 0
}

REDIS_ECR="public.ecr.aws/docker/library/redis:7-alpine"
NODE_ECR="public.ecr.aws/docker/library/node:22-bookworm"

# ------------------------------------------------------------ start ---------
compose_up() {
  require_runtime || return 1
  local flags=("--remove-orphans")
  [ "$(config_get MODE registry)" = "build" ] && flags+=("--build")
  info "Starting the stack (mode=$(config_get MODE registry)) ... output -> $LOG_FILE"
  run_logged bash -c "cd '$INSTALL_DIR' && '$DOCKER_BIN' compose up -d ${flags[*]}"
}

wait_for_ready() {
  local port i code
  port="$(config_get HOST_PORT 3000)"
  info "Waiting for http://127.0.0.1:${port}/api/readyz ..."
  for i in $(seq 1 90); do
    code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 "http://127.0.0.1:${port}/api/readyz" 2>/dev/null || echo 000)"
    if [ "$code" = "200" ]; then ok "Application is ready."; return 0; fi
    sleep 2
  done
  warn "Readiness did not turn green. Recent application logs:"
  compose_cmd logs --tail=25 app 2>&1 | sed 's/^/    /' || true
  return 1
}

run_migrations_and_seed() {
  info "Applying database migrations and the idempotent seed..."
  compose_cmd exec -T app ./node_modules/.bin/prisma migrate deploy >/dev/null 2>&1 \
    || warn "migrate step reported an issue (the container entrypoint also runs it on boot)"
  if [ "$(config_get AUTO_SEED true)" = "true" ]; then
    compose_cmd exec -T app ./node_modules/.bin/tsx scripts/seed.ts >/dev/null 2>&1 \
      || warn "seed step reported an issue (check logs)"
  fi
}

# ----------------------------------------------------------- self update ----
sanitize_git_remote() {
  # Older installs embedded the PAT in the remote URL; strip it and lock the file down.
  [ -d "$INSTALL_DIR/.git" ] || return 0
  local url clean
  url="$(git -C "$INSTALL_DIR" config --get remote.origin.url 2>/dev/null || true)"
  [ -n "$url" ] || return 0
  case "$url" in
    *://*:*@*)
      clean="$(printf '%s' "$url" | sed -E 's|://[^@]*@|://|')"
      git -C "$INSTALL_DIR" remote set-url origin "$clean"
      git -C "$INSTALL_DIR" config --local --unset credential.helper 2>/dev/null || true
      run_as_root chmod 600 "$INSTALL_DIR/.git/config"
      ok "Removed embedded credentials from the git remote." ;;
  esac
}

git_with_token() { # git_with_token <git args...>  — token only through an in-memory helper
  local token helper rc=0
  token="$(token_load || true)"
  if [ -z "$token" ]; then git -C "$INSTALL_DIR" "$@"; return $?; fi
  helper="$(mktemp -t portfolio-askpass.XXXXXX.sh)"
  umask 077
  cat >"$helper" <<ASKPASS
#!/bin/sh
case "\$1" in
  Username*) printf 'x-access-token\n' ;;
  Password*) printf '%s\n' "$token" ;;
esac
ASKPASS
  chmod 700 "$helper"
  GIT_ASKPASS="$helper" GIT_TERMINAL_PROMPT=0 git -C "$INSTALL_DIR" "$@" || rc=$?
  rm -f "$helper"
  return $rc
}

update_sources() {
  local branch="${1:-main}"
  is_installed || die "Nothing installed in $INSTALL_DIR yet — choose Install from the menu."
  sanitize_git_remote
  info "Fetching branch $branch ..."
  git_with_token fetch --depth 1 origin "$branch" || {
    warn "Fetch failed; the stored token may not have repository read access."
    token_ask || return 1
    git_with_token fetch --depth 1 origin "$branch" || return 1
  }
  local before after
  before="$(git -C "$INSTALL_DIR" rev-parse --short HEAD)"
  git -C "$INSTALL_DIR" reset --hard "origin/$branch" >/dev/null || return 1
  after="$(git -C "$INSTALL_DIR" rev-parse --short HEAD)"
  sanitize_git_remote
  if [ "$before" = "$after" ]; then ok "Already at $after (no changes)."; else ok "Updated $before -> $after"; fi
  write_state last_commit "$after"
  write_state last_branch "$branch"
}

deployment_summary() {
  local img port
  img="$(config_get PORTFOLIO_IMAGE unknown)"
  port="$(config_get HOST_PORT 3000)"
  hr
  printf '%s\n' "  ${C_BLD}Image${C_RST}    ${img}"
  printf '%s\n' "  ${C_BLD}Code${C_RST}     $(git -C "$INSTALL_DIR" rev-parse --short HEAD 2>/dev/null || echo n/a) on $(git -C "$INSTALL_DIR" rev-parse --abbrev-ref HEAD 2>/dev/null || echo n/a)"
  printf '%s\n' "  ${C_BLD}Console${C_RST}   http://127.0.0.1:${port}   (admin: /admin/login)"
  printf '%s\n' "  ${C_BLD}Recover${C_RST}   sudo portfolio-deploy doctor"
  printf '%s\n' "  ${C_BLD}Secrets${C_WS}  $CREDENTIALS_FILE (0600), $ENV_FILE (0600)"
  hr
}
