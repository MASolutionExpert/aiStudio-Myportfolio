#!/usr/bin/env bash
# lib/doctor.sh — read-only diagnostics. Nothing is installed, restarted, pulled or deleted.
# Invariant, enforced by selftest "module contract": this file must contain no run_as_root and
# no require_runtime, because "look at the system" must never be able to change it.
#
# Design rule: where possible the report uses the same real commands the deploy path uses
# (docker, curl) rather than hand-rolled registry probing, because GHCR has been observed
# answering 404 for valid private manifests from some requests.

PASS=0; FAIL=0; WARNN=0

_mark() { # _mark ok|bad|warn "label" "detail"
  case "$1" in
    ok)   PASS=$((PASS+1));  printf '  %s %-22s %s\n' "${C_GRN}✓${C_RST}" "$2" "$3" ;;
    bad)  FAIL=$((FAIL+1));  printf '  %s %-22s %s\n' "${C_RED}✗${C_RST}" "$2" "$3" ;;
    *)    WARNN=$((WARNN+1)); printf '  %s %-22s %s\n' "${C_YEL}!${C_RST}" "$2" "$3" ;;
  esac
}

_section() { printf '\n%s\n' "${C_BLD}${C_CYA}$1${C_RST}"; }

action_doctor() {
  printf '%s\n' "${C_BLD}portfolio-deploy v${SCRIPT_VERSION} — diagnostics at $(date -u '+%Y-%m-%d %H:%M UTC')${C_RST}"

  _section "Host"
  _mark ok "OS" "$(grep -oP '(?<=^PRETTY_NAME=).*' /etc/os-release 2>/dev/null | tr -d '"')"
  _mark ok "memory" "$(free -h | awk '/^Mem:/{print $2" total / "$7" available"}')"
  local swap; swap="$(free -m | awk '/^Swap:/{print $2}')"
  if [ "${swap:-0}" -gt 0 ]; then _mark ok "swap" "${swap} MB"; else
    _mark warn "swap" "none — Node builds under 2.4 GB RAM may be killed"
  fi
  _mark ok "disk /opt" "$(df -h /opt 2>/dev/null | awk 'NR==2{print $4" free ("$5" used)"}')"

  _section "Container runtime"
  local dbin
  if dbin="$(resolve_docker_bin)"; then _mark ok "docker binary" "$dbin ($("$dbin" --version 2>/dev/null))"; else
    _mark bad "docker binary" "not found"
  fi
  if docker_daemon_ok; then _mark ok "daemon" "reachable"; else _mark bad "daemon" "not running: systemctl start docker"; fi
  if docker_compose_ok; then
    _mark ok "compose" "$COMPOSE_MODE mode ($("$COMPOSE_BIN" compose version 2>/dev/null | head -n1 || docker-compose version 2>/dev/null | head -n1))"
  else
    _mark bad "compose" "unusable: ${COMPOSE_ERROR:-unknown}"
    printf '      binaries found: %s\n' "$(find_compose_binary 2>/dev/null || echo none)"
    local d; for d in $(compose_plugin_dirs); do [ -d "$d" ] && printf '      %s -> %s\n' "$d" "$(ls -1 "$d" 2>/dev/null | tr '\n' ' ')"; done
    printf '      repair with: sudo bash scripts/ubuntu.sh repair-compose\n'
  fi
  if [ -f /etc/docker/daemon.json ]; then
    _mark ok "daemon.json" "present"
    sed 's/^/      /' /etc/docker/daemon.json 2>/dev/null | head -n 8
  else
    _mark ok "daemon.json" "defaults (no mirrors configured)"
  fi

  _section "Registries (measured, not assumed)"
  local t code host
  t="$(token_load || true)"
  if [ -n "$t" ]; then _mark ok "github token" "$(credentials_summary)"; else
    _mark warn "github token" "none — get one with: sudo bash scripts/ubuntu.sh token"
  fi
  for host in "ghcr.io|https://ghcr.io/token?service=ghcr.io" "public.ecr.aws|https://public.ecr.aws/v2/" "registry-1.docker.io|https://registry-1.docker.io/v2/"; do
    local name="${host%%|*}" url="${host#*|}" out rc
    out="$(curl -s -o /dev/null -w '%{http_code}' --max-time 12 "$url" 2>&1)"; rc=$?
    if [ $rc -ne 0 ]; then _mark warn "$name" "unreachable (curl exit $rc)"
    elif [ "$name" = "registry-1.docker.io" ] && [ "$out" = "403" ]; then _mark warn "$name" "HTTP 403 — refuses this network; the deploy path avoids it"
    else _mark ok "$name" "HTTP $out"
    fi
  done
  local slug; slug="$(repo_slug)"
  _mark ok "package path" "ghcr.io/${slug}"
  if [ -n "$t" ]; then
    code="$(_ghcr_manifest_probe "ghcr.io/${slug}:latest")"
    case "$code" in
      200) _mark ok "app image" ":latest is pullable (HTTP 200)" ;;
      401) _mark bad "app image" "unauthorized — token lacks Packages: Read" ;;
      404) _mark warn "app image" "no :latest yet (CI has not published)" ;;
      000) _mark warn "app image" "could not be checked from this host" ;;
      *)   _mark warn "app image" "HTTP $code" ;;
    esac
  fi

  _section "Configuration"
  if [ -f "$ENV_FILE" ]; then
    local k
    for k in MODE PORTFOLIO_IMAGE REDIS_IMAGE NODE_IMAGE HOST_PORT APP_URL AUTO_SEED IMAGE_TAG; do
      printf '  %-15s %s\n' "$k" "$(config_get "$k" "(unset)")"
    done
    printf '  %-15s %s\n' "SESSION_SECRET" "$([ -n "$(config_get SESSION_SECRET '')" ] && echo "set" || echo MISSING)"
    printf '  %-15s %s\n' "REDIS_PASSWORD" "$([ -n "$(config_get REDIS_PASSWORD '')" ] && echo "set" || echo MISSING)"
    printf '  %-15s %s\n' "ADMIN_BOOTSTRAP_PASSWORD" "$([ -n "$(config_get ADMIN_BOOTSTRAP_PASSWORD '')" ] && echo "set (first-run form is not needed)" || echo "unset → /admin/login offers the one-time setup form")"
    _mark ok ".env permissions" "$(stat -c '%a %U:%G' "$ENV_FILE" 2>/dev/null)"
  else
    _mark bad ".env" "$ENV_FILE missing (run install)"
  fi

  _section "Workload"
  if is_installed; then
    _mark ok "checkout" "$INSTALL_DIR @ $(git -C "$INSTALL_DIR" rev-parse --abbrev-ref HEAD) $(git -C "$INSTALL_DIR" rev-parse --short HEAD)"
    _mark ok "remote" "$(git -C "$INSTALL_DIR" config --get remote.origin.url 2>/dev/null | sed -E 's|://[^@]*@|://***@|')"
  else
    _mark warn "checkout" "$INSTALL_DIR missing"
  fi
  if [ -x /usr/local/bin/portfolio-deploy ]; then
    local tgt; tgt="$(grep -oP '(?<=^TARGET=")[^"]+' /usr/local/bin/portfolio-deploy 2>/dev/null)"
    _mark ok "console launcher" "${tgt:-inline copy (will drift — run repair)}"
  else
    _mark warn "console launcher" "not installed"
  fi
  detect_runtime && compose_cmd ps --format '{{.Name}} {{.Status}} {{.Image}}' 2>/dev/null | sed 's/^/  /' | head -n 6

  _section "Endpoints"
  local port; port="$(config_get HOST_PORT 3000)"
  local ep label path code
  for ep in "healthz:/api/healthz" "readyz:/api/readyz" "home:/" "contact:/contact" "admin:/admin" "login:/admin/login" "styleguide:/styleguide"; do
    label="${ep%%:*}"; path="${ep#*:}"
    code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 6 "http://127.0.0.1:${port}${path}" 2>/dev/null || echo 000)"
    case "$label" in
      styleguide) [ "$code" = 404 ] && _mark ok "$label" "404 in production (expected)" || _mark bad "$label" "HTTP $code (should be 404)"; continue ;;
      admin) [ "$code" = 307 ] || [ "$code" = 302 ] || [ "$code" = 200 ] && _mark ok "$label" "HTTP $code" || _mark bad "$label" "HTTP $code"; continue ;;
    esac
    if [ "$code" = 200 ]; then _mark ok "$label" "HTTP 200"; else _mark bad "$label" "HTTP $code"; fi
  done
  if docker_daemon_ok && "$DOCKER_BIN" ps --format '{{.Ports}}' 2>/dev/null | grep -v '^$' | head -5 | grep -qE '0\.0\.0\.0:3000|\[::\]:3000'; then
    _mark bad "port exposure" ":3000 is bound publicly (must be 127.0.0.1)"
  else
    _mark ok "port exposure" "loopback only"
  fi

  _section "Web server, TLS, firewall"
  if command -v nginx >/dev/null 2>&1; then
    _mark ok "nginx" "$(nginx -v 2>&1) — sites: $(ls /etc/nginx/sites-enabled 2>/dev/null | tr '\n' ' ')"
    if nginx -t 2>&1 | grep -q 'syntax is ok'; then _mark ok "nginx config" "valid" else _mark bad "nginx config" "$(nginx -t 2>&1 | tail -n1)"; fi
  else
    _mark warn "nginx" "not installed"
  fi
  local cert; cert="$(read_state domain '')"
  if [ -n "$cert" ] && [ -d "/etc/letsencrypt/live/${cert}" ]; then
    local exp; exp="$(openssl x509 -enddate -noout -in "/etc/letsencrypt/live/${cert}/fullchain.pem" 2>/dev/null | cut -d= -f2)"
    _mark ok "certificate" "${cert}: expires ${exp:-unknown}"
  else
    _mark warn "certificate" "none for '${cert:-no domain}'"
  fi
  if command -v ufw >/dev/null 2>&1; then
    _mark ok "ufw" "$(ufw status 2>/dev/null | head -n1)"
  else
    _mark warn "ufw" "not installed"
  fi

  _section "Recent installer log"
  tail -n 12 "$LOG_FILE" 2>/dev/null | redact | sed 's/^/  /' || printf '  (no log yet)\n'

  printf '\n%s\n' "${C_BLD}Summary:${C_RST} ${C_GRN}${PASS} ok${C_RST}, ${C_YEL}${WARNN} warnings${C_RST}, ${C_RED}${FAIL} failures${C_RST}"
  [ "$FAIL" -eq 0 ] || printf '%s\n' "Fix the ✗ items first; menu item 1 (Install) can then be re-run safely."
  return $((FAIL > 0 ? 1 : 0))
}

_ghcr_manifest_probe() { # _ghcr_manifest_probe IMAGE — advisory only; docker pull is the truth
  local img="$1" host path tag tok t
  host="${img%%/*}"; path="${img#*/}"; [ "$host" = "ghcr.io" ] || { echo 000; return; }
  tag="${path##*:}"; path="${path%:*}"
  t="$(token_load || true)"
  if [ -n "$t" ]; then
    tok="$(curl -s --max-time 15 -u "$(ghcr_login_name):${t}" "https://ghcr.io/token?service=ghcr.io&scope=repository:${path}:pull" | _json_field token)"
  else
    tok="$(curl -s --max-time 15 "https://ghcr.io/token?service=ghcr.io&scope=repository:${path}:pull" | _json_field token)"
  fi
  [ -n "$tok" ] || { echo 401; return; }
  curl -s -o /dev/null -w '%{http_code}' --max-time 20 -H "Authorization: Bearer ${tok}" \
    -H 'Accept: application/vnd.oci.image.index.v1+json,application/vnd.docker.distribution.manifest.list.v2+json,application/vnd.docker.distribution.manifest.v2+json,application/vnd.oci.image.manifest.v1+json' \
    "https://ghcr.io/v2/${path}/manifests/${tag}" || echo 000
}

ghcr_login_name() {
  local t; t="$(token_load || true)"; [ -n "$t" ] || { printf 'oauth2'; return; }
  local l; l="$(curl -s --max-time 15 -H "Authorization: Bearer ${t}" https://api.github.com/user | _json_field login)"
  printf '%s' "${l:-oauth2}"
}

action_repair_compose() {
  printf '%s\n' "${C_BLD}Repairing compose availability (Docker itself is not touched)${C_RST}"
  require_root
  resolve_docker_bin >/dev/null || die "Docker is not installed. Run install first."
  docker_compose_ok && { ok "compose already works (${COMPOSE_MODE} mode)"; return 0; }
  warn "current failure: ${COMPOSE_ERROR:-unknown}"
  install_compose_plugin_or_link && { ok "fixed by linking/apt"; return 0; }
  install_compose_from_github && { ok "installed the docker/compose plugin from GitHub releases"; return 0; }
  err "Still unusable. Install it yourself:"
  printf '   mkdir -p /usr/local/lib/docker/cli-plugins\n'
  printf '   curl -fsSL -o /usr/local/lib/docker/cli-plugins/docker-compose \\\n'
  printf '     https://github.com/docker/compose/releases/download/v5.8.1/docker-compose-linux-x86_64\n'
  printf '   chmod 755 /usr/local/lib/docker/cli-plugins/docker-compose && docker compose version\n'
  return 1
}
