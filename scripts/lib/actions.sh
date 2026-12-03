#!/usr/bin/env bash
# lib/actions.sh — what each menu entry actually does.
#
# Every action is idempotent: running install twice must not damage a working host.

# ----------------------------------------------------------- sources --------
ensure_sources() {
  token_persist_if_missing
  if is_installed; then
    info "Repository present at $INSTALL_DIR ($(git -C "$INSTALL_DIR" rev-parse --short HEAD 2>/dev/null))."
    return 0
  fi
  info "No checkout yet in $INSTALL_DIR — fetching it now."
  run_as_root mkdir -p "$(dirname "$INSTALL_DIR")"
  local token url
  # SSH deploy keys and HTTPS tokens both work; prefer a key if one is configured.
  if ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new -T git@github.com 2>&1 \
       | grep -qi 'successfully authenticated'; then
    if run_as_root git clone --depth 1 "git@github.com:${GITHUB_REPO}.git" "$INSTALL_DIR" 2>&1 | redact; then
      ok "Cloned over SSH (deploy key)."
      return 0
    fi
    warn "SSH clone failed; trying the token."
  fi
  token="$(token_load || true)"
  [ -n "$token" ] || { token_ask || return 1; token="$(token_load)"; }
  url="https://github.com/${GITHUB_REPO}.git"
  local helper rc=0
  helper="$(mktemp -t portfolio-askpass.XXXXXX.sh)"; umask 077
  printf '#!/bin/sh\ncase "$1" in\n  Username*) printf "x-access-token\\n" ;;\n  Password*) printf "%%s\\n" "%s" ;;\nesac\n' "$token" >"$helper"
  chmod 700 "$helper"
  GIT_ASKPASS="$helper" GIT_TERMINAL_PROMPT=0 run_as_root git clone --depth 1 "$url" "$INSTALL_DIR" 2>&1 | redact || rc=$?
  rm -f "$helper"
  [ "$rc" -eq 0 ] || { err "Clone failed — check the token has Contents: Read."; return 1; }
  ok "Cloned over HTTPS (token used once, never stored in the remote URL)."
  sanitize_git_remote
}

# ----------------------------------------------------------- install --------
action_install() {
  [ -f "$INSTALL_DIR/docker-compose.yml" ] || [ -f "$ENV_FILE" ] || {
    info "Step 1 — GitHub access. The token is required for the private repository AND the private container image."
    token_ask || die "No token, cannot continue."
  } || true

  banner
  info "Step 2 — host prerequisites."
  install_host_prerequisites
  ensure_swap_if_low_ram
  require_runtime || die "Docker/Compose could not be prepared."

  info "Step 3 — application source."
  ensure_sources || die "Could not obtain the repository."

  info "Step 4 — configuration and secrets."
  ensure_secrets
  ask_domain_and_tls
  prompt_admin_account

  info "Step 5 — container images."
  resolve_images || die "No image could be obtained or built."

  info "Step 6 — starting the stack."
  compose_up || die "docker compose failed to start the stack (see logs)."
  wait_for_ready || warn "The app is not reporting ready yet — check Doctor."

  info "Step 7 — web server."
  write_nginx_site "${DOMAIN:-_}" "${TLS:-0}" || warn "Nginx not reloaded."
  configure_ufw_safe
  [ "${TLS:-0}" = "1" ] && [ -n "${DOMAIN:-}" ] && issue_certificate "$DOMAIN" "${SSL_EMAIL:-admin@${DOMAIN}}" || true

  run_migrations_and_seed
  install_cli_launcher
  write_state installed_at "$(date -u +%FT%TZ)"
  deployment_summary
  ok "Install finished."
}

ask_domain_and_tls() {
  local ans
  DOMAIN="$(read_state domain "")"
  if [ "${ASK_YES:-0}" -eq 1 ]; then DOMAIN="${DOMAIN:-}"; TLS="${TLS:-0}"; return 0; fi
  ui_read ans "Public domain (blank = IP only) [${DOMAIN:-none}]: " 0 ""
  [ -n "${ans:-}" ] && DOMAIN="$ans"
  [ -n "$DOMAIN" ] && write_state domain "$DOMAIN"
  TLS=0
  if [ -n "$DOMAIN" ]; then
    printf '%s\n' "  1) HTTP only for now     2) HTTPS with Let's Encrypt     3) HTTPS with my own certificate"
    ui_read ans "Choose [1/2/3] (default 2): " 0 "2"
    case "${ans:-2}" in
      2) TLS=1; ui_read SSL_EMAIL "Email for Let's Encrypt notices [admin@${DOMAIN}]: " 0 ""; SSL_EMAIL="${SSL_EMAIL:-admin@${DOMAIN}}";
         [ -n "${SSL_EMAIL:-}" ] && write_state ssl_email "$SSL_EMAIL" ;;
      3) TLS=1; warn "Put your cert/key under /etc/letsencrypt/live/${DOMAIN}/ then choose 'Domain and HTTPS' from the menu."; ;;
      *) TLS=0 ;;
    esac
  fi
  HOST_PORT="$(read_state host_port 3000)"
  config_set APP_URL "http${TLS:+s}://${DOMAIN:-localhost}:${HOST_PORT}"
  config_set DOMAIN "$DOMAIN"
  info "URL: $(config_get APP_URL '')"
}

prompt_admin_account() {
  # Creates the admin through bootstrap env vars, so the public one-time setup form on
  # /admin/login never has to be exposed on a fresh, indexed host.
  if [ -n "$(config_get ADMIN_BOOTSTRAP_PASSWORD "")" ]; then
    info "An admin bootstrap password is already configured; leaving it untouched."
    return 0
  fi
  local user email pass pass2
  printf '%s\n' "${C_CYL}Administrator account (created automatically on first boot).${C_RST}"
  ui_read user "  username [admin]: " 0 "admin"
  ui_read email "  email    [admin@example.com]: " 0 "admin@example.com"
  while :; do
    ui_secret pass "  password [Enter = skip, use the web setup form]: " || pass=""
    [ -z "$pass" ] && { warn "Skipped. Until you claim it, /admin/login shows the first-run setup form to anyone who reaches the site."; return 0; }
    if [ "${#pass}" -lt 12 ]; then warn "Use at least 12 characters."; continue; fi
    ui_secret pass2 "  repeat password: " || pass2=""
    [ "$pass" = "$pass2" ] && break
    warn "Passwords did not match, try again."
  done
  config_set ADMIN_BOOTSTRAP_USERNAME "$user"
  config_set ADMIN_BOOTSTRAP_EMAIL "$email"
  config_set ADMIN_BOOTSTRAP_PASSWORD "$pass"
  unset pass pass2
  ok "Admin will be created on first container boot (user: ${user})."
}

# ------------------------------------------------------------ update --------
action_update() {
  require_root
  is_installed || { action_install; return; }
  token_load >/dev/null || { info "A GitHub token is needed to fetch the image and the code."; token_ask || die "no token"; }
  create_host_backup || warn "Backup failed; continuing."
  update_sources "$(read_state last_branch main)" || die "git update failed"
  require_runtime || die "runtime problem"
  docker_login_ghcr || die "registry login failed"
  resolve_images || die "no image available"
  compose_up || die "compose up failed after update"
  run_migrations_and_seed
  wait_for_ready && ok "Update complete." || warn "Update finished but readiness is not green — run Doctor."
  install_cli_launcher
  deployment_summary
}

action_status() {
  # read-only: must never install or start anything
  detect_runtime || { err "Docker is not available; run Install first."; return 1; }
  printf '%s\n' "${C_BLD}Containers${C_RST}"
  compose_cmd ps 2>&1 | sed 's/^/  /'
  printf '\n%s\n' "${C_BLD}Endpoints${C_RST}"
  local port; port="$(config_get HOST_PORT 3000)"
  local label path code
  for label_path in "healthz:/api/healthz" "readyz:/api/readyz" "home:/" "contact:/contact" "admin:/admin/login"; do
    label="${label_path%%:*}"; path="${label_path#*:}"
    code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 6 "http://127.0.0.1:${port}${path}" 2>/dev/null || echo 000)"
    printf '  %-10s %-16s %s\n' "$label" "$path" "$code"
  done
  printf '\n%s\n' "${C_BLD}Versions${C_RST}"
  printf '  image      %s\n' "$(config_get PORTFOLIO_IMAGE unknown)"
  printf '  code       %s (%s)\n' "$(git -C "$INSTALL_DIR" rev-parse --short HEAD 2>/dev/null || echo n/a)" "$(git -C "$INSTALL_DIR" rev-parse --abbrev-ref HEAD 2>/dev/null || echo n/a)"
  printf '  installer  v%s\n' "$SCRIPT_VERSION"
  printf '  access     %s\n' "$(credentials_summary)"
}

action_logs() {
  detect_runtime || { err "Docker is not available; run Install first."; return 1; }
  local sub
  printf '%s\n' "  1) application (follow)   2) application (last 80)   3) nginx access/error"
  printf '%s\n' "  4) installer log          5) redis"
  ui_read sub "Pick from the list above: " 0 ""
  detect_runtime || { err "Docker is not available; run Install first."; return 1; }
  case "$sub" in
    1) compose_cmd logs -f --tail=80 app ;;
    2) compose_cmd logs --tail=80 app | sed 's/^/  /' ;;
    3) run_as_root tail -n 60 /var/log/nginx/access.log; run_as_root tail -n 30 /var/log/nginx/error.log ;;
    4) tail -n 100 "$LOG_FILE" | redact ;;
    5) compose_cmd logs --tail=60 redis | sed 's/^/  /' ;;
    *) warn "Cancelled." ;;
  esac
}

action_database() {
  local sub
  printf '%s\n' "  1) create backup (WAL-safe)  2) list backups       3) integrity check"
  printf '%s\n' "  4) restore from a backup     5) table row counts"
  ui_read sub "${C_CYL}Pick [1-5]: ${C_RST}" 0 ""
  case "$sub" in
    1) create_host_backup && ls -1 "$BACKUP_DIR" | tail -n 5 ;;
    2) ls -lh "$BACKUP_DIR" 2>/dev/null | tail -n 12 ;;
    3) detect_runtime && compose_cmd exec -T app node -e '
        const{PrismaClient}=require("@prisma/client");const p=new PrismaClient();
        p.$queryRawUnsafe("PRAGMA integrity_check;").then(r=>{console.log("integrity:",JSON.stringify(r));return p.$disconnect()}).catch(async e=>{console.error(String(e));await p.$disconnect();process.exit(1)})' ;;
    4) local f; ui_read f "archive path: " 0 ""; [ -f "$f" ] || { err "not found"; return 1; }
       ask_confirm "Stop the app and restore ${f}?" N || return 0
       ensure_secrets; compose_cmd stop app || true
       bash "$INSTALL_DIR/scripts/restore-test.sh" "$f" || warn "restore script reported a problem" ;;
    5) detect_runtime && compose_cmd exec -T app node -e '
        const{PrismaClient}=require("@prisma/client");const p=new PrismaClient();
        (async()=>{for(const t of ["admin_users","pages","projects","media_assets","consultation_requests","audit_events","admin_sessions","rate_limit_buckets"]){
          try{const c=await p.$queryRawUnsafe("SELECT COUNT(*) AS n FROM "+t);console.log("  "+t+": "+(c[0]?.n ?? c[0]?.COUNT ?? "?"))}catch(e){console.log("  "+t+": n/a")}}
          await p.$disconnect()})()' ;;
    *) info "Cancelled." ;;
  esac
}

action_network() {
  local sub
  printf '%s\n' "  1) change domain / re-apply nginx      2) issue or renew TLS (Let's Encrypt)"
  printf '%s\n' "  3) firewall status and rules           4) verify DNS points here"
  ui_read sub "Pick from the list above: " 0 ""
  case "$sub" in
    1) DOMAIN=""; ask_domain_and_tls; write_nginx_site "${DOMAIN:-_}" "${TLS:-0}"
       [ "${TLS:-0}" = 1 ] && issue_certificate "$DOMAIN" "${SSL_EMAIL:-admin@${DOMAIN}}" ;;
    2) local d; d="$(read_state domain)"; [ -n "$d" ] || ui_read d "domain: " 0 "" 
       local e; e="$(read_state ssl_email "admin@${d}")"; issue_certificate "$d" "$e" ;;
    3) run_as_root ufw status verbose 2>/dev/null | head -n 20; ss -Htlnp 2>/dev/null | awk '{print "  "$4}' | head -n 10 ;;
    4) local d; d="$(read_state domain)"; [ -n "$d" ] || { err "no domain recorded"; return 1; }
       local a; a="$(getent hosts "$d" | awk '{print $1}' | head -n1)"
       local ip; ip="$(curl -4 -fsS --max-time 12 https://api.ipify.org 2>/dev/null || echo unknown)"
       printf '  %s resolves to %s ; this server egresses as %s\n' "$d" "${a:-no-answer}" "$ip"
       [ -n "$a" ] && [ "$a" = "$ip" ] && ok "DNS matches this host." || warn "If they differ, the certificate request will fail." ;;
    *) info "Cancelled." ;;
  esac
}

action_token() {
  printf '%s\n' "  Current: $(credentials_summary)"
  printf '%s\n' "  1) replace the stored token        2) verify it again"
  printf '%s\n' "  3) remove it from this server      4) cancel"
  local sub; ui_read sub "${C_CYL}Pick [1-4]: ${C_RST}" 0 ""
  case "$sub" in
    1) local t
       ui_secret t "New token (hidden): " || t=""
       [ -n "$t" ] || { warn "Empty, nothing changed."; return 0; }
       if token_validate "$t"; then token_store "$t"; ok "Replaced."; else err "Rejected; the old token is untouched."; fi ;;
    2) local t; t="$(token_load || true)"; [ -n "$t" ] || { err "No token to verify."; return 1; }
       token_validate "$t" ;;
    3) ask_confirm "Remove the stored token? later runs must supply a new one" N && token_forget ;;
    *) info "Cancelled." ;;
  esac
}

action_rollback() {
  detect_runtime || { err "Docker is not available; run Install first."; return 1; }
  local list; list="$("$DOCKER_BIN" images --format '{{.Repository}}:{{.Tag}} {{.ID}} {{.CreatedSince}}' | grep -E 'aistudio-myportfolio|portfolio-app' | head -n 6)"
  [ -n "$list" ] || { err "No local application images found."; return 1; }
  printf '%s\n' "Available images:"; printf '  %s\n' $list
  ui_read pick "Type the full repo:tag to roll back to: " 0 "" 
  [ -n "$pick" ] || { info "Cancelled."; return 0; }
  "$DOCKER_BIN" image inspect "$pick" >/dev/null 2>&1 || { err "Unknown image $pick"; return 1; }
  config_set PORTFOLIO_IMAGE "$pick"
  config_set MODE registry
  compose_up && wait_for_ready && ok "Rolled back to $pick." || warn "Rollback started but health is not green."
}

action_containers() {
  local sub
  printf '%s\n' "  1) restart   2) stop   3) start   4) shell in the app container   5) prune old images"
  ui_read sub "${C_CYL}Pick [1-5]: ${C_RST}" 0 ""
  detect_runtime || { err "Docker is not available; run Install first."; return 1; }
  case "$sub" in
    1) compose_cmd restart && wait_for_ready ;;
    2) compose_cmd stop ;;
    3) compose_cmd up -d --no-build && wait_for_ready ;;
    4) compose_cmd exec app bash || compose_cmd exec app sh ;;
    5) "$DOCKER_BIN" image prune -f --filter "until=168h" 2>/dev/null | tail -n 2 ;;
    *) info "Cancelled." ;;
  esac
}

action_edit_env() {
  local ed="${EDITOR:-nano}"
  [ -f "$ENV_FILE" ] || ensure_secrets
  printf '%s\n' "Editing $ENV_FILE (mode $(stat -c '%a' "$ENV_FILE" 2>/dev/null))"
  "$ed" "$ENV_FILE" || { warn "editor failed"; return 1; }
  detect_runtime || { err "Docker is not available; run Install first."; return 1; }
  ask_confirm "Apply the new settings now (recreate containers)?" Y && { compose_cmd up -d --no-build; wait_for_ready; }
}

action_uninstall() {
  detect_runtime || { err "Docker is not available; nothing to remove."; return 1; }
  printf '%s\n' "${C_RED}This removes containers, the nginx site and (optionally) ALL data.${C_RST}"
  ask_confirm "First create a final backup?" Y && create_host_backup
  ask_confirm "Stop and remove the containers?" N || return 0
  compose_cmd down --remove-orphans || true
  ask_confirm "Also delete the persistent volumes (database AND uploaded media)? This is irreversible." N || {
    warn "Volumes kept: portfolio_database, portfolio_storage"; return 0; }
  run_as_root docker volume rm portfolio_database portfolio_storage 2>/dev/null || true
  run_as_root rm -f "$NGINX_SITE" "$NGINX_LINK" && run_as_root systemctl reload nginx || true
  ask_confirm "Remove $INSTALL_DIR and the stored token too?" N || return 0
  run_as_root rm -rf "$INSTALL_DIR" "$STATE_FILE"
  token_forget
  ok "Uninstalled."
}

install_cli_launcher() {
  # /usr/local/bin/portfolio-deploy execs the repository copy: one script, no version drift.
  local target="$INSTALL_DIR/scripts/ubuntu.sh"
  [ -f "$target" ] || { warn "no installer script at $target"; return 0; }
  if [ -x /usr/local/bin/portfolio-deploy ] && grep -qF "TARGET=\"$target\"" /usr/local/bin/portfolio-deploy 2>/dev/null; then
    return 0
  fi
  local tmp; tmp="$(mktemp)"
  cat >"$tmp" <<LAUNCH
#!/usr/bin/env bash
# portfolio-deploy launcher v${SCRIPT_VERSION} — delegates to the checkout, so updates apply at once.
TARGET="$target"
exec bash "\$TARGET" "\$@"
LAUNCH
  run_as_root install -m 755 "$tmp" /usr/local/bin/portfolio-deploy
  rm -f "$tmp"
  ok "Console installed: portfolio-deploy"
}
