#!/usr/bin/env bash
# lib/image.sh — container runtime prerequisites and registry access.
#
# Contract: a working Docker + Compose, then a real `docker pull` from GHCR. Anything
# that depends on registry-1.docker.io is avoided (it 403s on blocked networks) and any
# TLS-timeout host found earlier in the run is not retried.

COMPOSE_MODE=""      # plugin | standalone | ""
COMPOSE_BIN=""
COMPOSE_ERROR=""
REGISTRY_STATE=""    # "host=state;" pairs: ok | auth | blocked | down
DOCKER_READY="${DOCKER_READY:-0}"

registry_state()    { printf '%s' "$REGISTRY_STATE" | tr ';' '\n' | grep -m1 "^$1=" | cut -d= -f2-; }
remember_registry() { REGISTRY_STATE="${REGISTRY_STATE}${1}=${2};"; }

# ------------------------------------------------------------ compose -------
compose_plugin_dirs() {
  printf '%s\n' /usr/local/lib/docker/cli-plugins /usr/libexec/docker/cli-plugins \
    /usr/lib/docker/cli-plugins /usr/local/libexec/docker/cli-plugins \
    "${HOME:-/root}/.docker/cli-plugins" /usr/lib/cli /snap/docker/current/cli-plugins
}

find_compose_binary() {
  local d c
  for d in $(compose_plugin_dirs); do
    [ -x "$d/docker-compose" ] && { printf '%s\n' "$d/docker-compose"; return 0; }
  done
  for c in /usr/local/bin/docker-compose /usr/bin/docker-compose /snap/bin/docker-compose; do
    [ -x "$c" ] && { printf '%s\n' "$c"; return 0; }
  done
  command -v docker-compose 2>/dev/null
}

docker_compose_ok() { # detects compose and REMEMBERS why it failed
  COMPOSE_MODE=""; COMPOSE_BIN=""; COMPOSE_ERROR=""
  local bin out
  bin="$(resolve_docker_bin)" || { COMPOSE_ERROR="docker binary not found"; return 1; }
  if out="$("$bin" compose version 2>&1)"; then
    COMPOSE_MODE="plugin"; COMPOSE_BIN="$bin"; return 0
  fi
  COMPOSE_ERROR="$out"
  if out="$(docker-compose version 2>&1)"; then
    COMPOSE_MODE="standalone"; COMPOSE_BIN="$(command -v docker-compose)"; return 0
  fi
  [ -n "$out" ] && COMPOSE_ERROR="$COMPOSE_ERROR | docker-compose: $out"
  return 1
}

install_compose_from_github() {
  # The official docker/compose release ships a CLI-plugin layout binary; github.com is
  # reachable from hosts where registry-1.docker.io is not. Digest is verified.
  local dir=/usr/local/lib/docker/cli-plugins tmp arch json tag url sum got
  case "$(uname -m)" in
    x86_64|amd64) arch="linux-x86_64" ;;
    aarch64|arm64) arch="linux-aarch64" ;;
    armv7l) arch="linux-armv7" ;;
    ppc64le) arch="linux-ppc64le" ;;
    s390x) arch="linux-s390x" ;;
    *) err "No docker/compose build for $(uname -m)"; return 1 ;;
  esac
  if [ -x "$dir/docker-compose" ]; then
    info "Compose plugin already present at $dir/docker-compose"
  else
    json="$(curl -fsSL --max-time 25 https://api.github.com/repos/docker/compose/releases/latest 2>/dev/null)" || {
      err "Could not reach api.github.com. Check the token/network: portfolio-deploy doctor"; return 1; }
    tag="$(_json_field tag_name <<<"$json")"
    url="$(_release_asset_url "$json" "$arch")"
    [ -n "$url" ] || { err "No $arch asset in docker/compose $tag"; return 1; }
    info "Installing Compose $tag from github.com (sha256 verified)..."
    tmp="$(mktemp)"
    run_as_root curl -fL --retry 3 --max-time 240 -o "$tmp" "$url" || { rm -f "$tmp"; err "Download failed"; return 1; }
    sum="$(curl -fsSL --max-time 40 "$url.sha256" 2>/dev/null | awk '{print $1}' | tr -d '\r')"
    got="$(sha256sum "$tmp" | awk '{print $1}')"
    if [ -n "$sum" ] && [ "$sum" != "$got" ]; then
      rm -f "$tmp"; err "sha256 mismatch (expected $sum, got $got) — refusing to install"
      return 1
    fi
    [ -n "$sum" ] && ok "sha256 verified: $got" || warn "No published checksum; installing unverified binary."
    run_as_root mkdir -p "$dir"
    run_as_root install -m 755 "$dir" "$dir" >/dev/null 2>&1 || true
    run_as_root install -m 755 "$tmp" "$dir/docker-compose"
    run_as_root ln -sf "$dir/docker-compose" /usr/local/bin/docker-compose 2>/dev/null || true
    rm -f "$tmp"
  fi
  docker_compose_ok
}

docker_compose_ok_final() { docker_compose_ok; }

# --------------------------------------------------------------- docker -----
resolve_docker_bin() {
  local c p
  if [ -n "${DOCKER_BIN:-}" ] && [ -x "${DOCKER_BIN:-}" ]; then printf '%s' "$DOCKER_BIN"; return 0; fi
  if c="$(command -v docker 2>/dev/null)" && [ -n "$c" ]; then DOCKER_BIN="$c"; printf '%s' "$c"; return 0; fi
  for p in /usr/local/bin/docker /usr/bin/docker /snap/bin/docker /usr/bin/docker.io; do
    if [ -x "$p" ]; then DOCKER_BIN="$p"; printf '%s' "$p"; return 0; fi
  done
  return 1
}

detect_runtime() {
  # Read-only discovery: no apt, no install, no daemon start. Used by doctor/status/logs.
  DOCKER_BIN="$(resolve_docker_bin || true)"
  docker_compose_ok || true
  [ -n "$DOCKER_BIN" ]
}

docker_daemon_ok() { local b; b="$(resolve_docker_bin)" || return 1; "$b" info >/dev/null 2>&1; }

start_docker_daemon() {
  docker_daemon_ok && return 0
  run_as_root systemctl enable --now docker >/dev/null 2>&1 || true
  local i; for i in 1 2 3 4 5 6 7 8; do docker_daemon_ok && return 0; sleep 2; done
  return 1
}

install_docker_engine() {
  info "Installing Docker Engine (Ubuntu archive, then official repo as a fallback)..."
  apt_update_once || warn "apt-get update reported a problem; continuing."
  if DEBIAN_FRONTEND=noninteractive run_as_root apt-get install -y --no-install-recommends docker.io 2>/dev/null; then
    ok "Installed docker.io from the Ubuntu archive."
  elif add_official_docker_repo && apt_update_once && \
       DEBIAN_FRONTEND=noninteractive run_as_root apt-get install -y --no-install-recommends \
         docker-ce docker-ce-cli containerd.io 2>/dev/null; then
    ok "Installed docker-ce from the official repository."
  else
    err "Could not install Docker from apt. Install it manually, then re-run."
    return 1
  fi
  start_docker_daemon || { err "docker daemon is not reachable after install"; return 1; }
  resolve_docker_bin >/dev/null || { err "docker binary missing after install"; return 1; }
  install_docker_done=1
}

apt_update_once() {
  local stamp=/run/portfolio-deploy.apt-updated
  [ -f "$stamp" ] && return 0
  run_as_root apt-get update -qq >/dev/null 2>&1
  local rc=$?
  : >"$stamp" 2>/dev/null || run_as_root touch "$stamp" 2>/dev/null || true
  return $rc
}

add_official_docker_repo() {
  local codename
  codename="$(. /etc/os-release 2>/dev/null && printf '%s' "${UBUNTU_CODENAME:-$VERSION_CODENAME}" || echo jammy)"
  [ -n "$codename" ] || codename=jammy
  run_as_root install -m 0755 -d /etc/apt/keyrings || return 1
  run_as_root curl -fsSL --max-time 60 https://download.docker.com/linux/ubuntu/gpg \
      -o /etc/apt/keyrings/docker.asc || return 1
  run_as_root chmod a+r /etc/apt/keyrings/docker.asc
  printf 'deb [arch=%s signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu %s stable\n' \
    "$(dpkg --print-architecture 2>/dev/null || echo amd64)" "$codename" \
    | run_as_root tee /etc/apt/sources.list.d/docker.list >/dev/null || return 1
  return 0
}

# --------------------------------------------------------------- runtime ----
require_runtime() {
  # Docker + Compose + a live daemon. Idempotent and cheap on re-runs.
  if [ "${RUNTIME_READY:-0}" = "1" ] && docker_compose_ok; then return 0; fi
  if ! resolve_docker_bin >/dev/null; then
    install_docker_engine || return 1
  fi
  start_docker_daemon || die "The docker daemon is not running. Start it: systemctl start docker"
  if ! docker_compose_ok; then
    warn "Compose missing or broken: ${COMPOSE_ERROR:-unknown}"
    install_compose_plugin_or_link || install_compose_from_github || return 1
  fi
  RUNTIME_READY=1
  ok "Runtime ready: $("$DOCKER_BIN" --version 2>/dev/null | head -n1), compose ($COMPOSE_MODE)."
}

install_compose_plugin_or_link() {
  local existing dest=/usr/local/lib/docker/cli-plugins/docker-compose
  existing="$(find_compose_binary || true)"
  if [ -n "$existing" ]; then
    case "$existing" in
      */cli-plugins/docker-compose)
        info "Linking existing compose plugin ($existing)."
        run_as_root mkdir -p "$(dirname "$dest")"
        run_as_root ln -sf "$existing" "$dest"
        docker_compose_ok && return 0 ;;
      *) info "Found standalone compose at $existing." ;;
    esac
  else
    apt_update_once >/dev/null 2>&1 || true
    DEBIAN_FRONTEND=noninteractive run_as_root apt-get install -y --no-install-recommends docker-compose-plugin 2>/dev/null \
      || DEBIAN_FRONTEND=noninteractive run_as_root apt-get install -y --no-install-recommends docker-compose-v2 2>/dev/null \
      || true
    docker_compose_ok && return 0
  fi
  docker_compose_ok
}

compose_cmd() { ( cd "${INSTALL_DIR:-/opt/portfolio}" && \
  case "$COMPOSE_MODE" in
    standalone) "$COMPOSE_BIN" "$@" ;;
    *) "$DOCKER_BIN" compose "$@" ;;
  esac ); }

run_docker() { require_runtime || return 1; "$DOCKER_BIN" "$@"; }

# ---------------------------------------------------------------- pull ------
docker_login_ghcr() {
  local token login
  token="$(token_load || true)"
  [ -n "$token" ] || { token_ask || return 1; token="$(token_load || true)"; }
  [ -n "$token" ] || return 1
  login="$(printf '%s' "$token" | curl -s --max-time 15 -H "Authorization: Bearer ${token}" \
      https://api.github.com/user | python3 -c 'import json,sys
try: print((json.load(sys.stdin) or {}).get("login",""))
except Exception: print("")' 2>/dev/null)"
  [ -n "$login" ] || login="oauth2"
  GITHUB_LOGIN="$login"
  if printf '%s' "$token" | "$DOCKER_BIN" login ghcr.io --username "$login" --password-stdin >/dev/null 2>&1; then
    ok "Logged in to ghcr.io as $login."
    return 0
  fi
  err "ghcr.io rejected the login. Does the token have Packages: Read?"
  return 1
}

pull_image() { # pull_image IMAGE — classified failures, no pointless retries
  local img="$1" host out rc
  host="${img%%/*}"
  if [ "$(registry_state "$host")" = "down" ]; then
    warn "Skipping $img: $host was unreachable earlier in this run."; return 1
  fi
  "${DOCKER_BIN:-docker}" image inspect "$img" >/dev/null 2>&1 && { info "Already local: $img"; return 0; }
  info "Pulling $img ..."
  if out="$( { run_logged timeout "${PULL_TIMEOUT:-600}" "$DOCKER_BIN" pull "$img"; } 2>&1 )"; then rc=0; else rc=$?; fi
  printf '%s\n' "$out" | tail -n 3 | sed 's/^/    /'
  [ "$rc" -eq 0 ] && { ok "Pulled $img"; remember_registry "$host" ok; return 0; }
  case "$out" in
    *unauthorized*|*"authentication required"*)
      warn "$host says unauthorized: either the token lacks Packages: Read, or the package is private."
      hint "Fix 1: menu item 'GitHub access' -> re-enter the token."
      hint "Fix 2: or publish the packages on github.com -> your profile -> Packages ->"
      hint "        aistudio-myportfolio (+ -redis, -base) -> Package settings -> Change visibility."
      remember_registry "$host" auth ;;
    *"TLS handshake timeout"*|*"no such host"*|*"dial tcp"*|*"context deadline exceeded"*)
      warn "$host is unreachable from this server (network). It will be skipped from now on."
      remember_registry "$host" down ;;
    *"403 Forbidden"*)
      warn "$host refuses this network (403). Retries, mirrors and logins cannot fix that."
      remember_registry "$host" blocked ;;
    *manifest*unknown*|*"not found"*)
      warn "$img is not published in $host (build the image locally instead)." ;;
    *) warn "Pull failed for $img (exit $rc)." ;;
  esac
  return 1
}

_release_asset_url() { # _release_asset_url JSON ARCH -> browser_download_url of the release binary
  RELEASE_JSON="$1" ARCH="$2" python3 - <<'PYEOF'
import json, os
try:
    d = json.loads(os.environ["RELEASE_JSON"])
except Exception:
    raise SystemExit(0)
want = os.environ["ARCH"]
for a in d.get("assets", []):
    name = a.get("name", "")
    if name.endswith(want) and not name.endswith((".sha256", ".json", ".sig")):
        print(a["browser_download_url"])
        break
PYEOF
}

_json_field() { # _json_field NAME  (stdin JSON, tolerant of pretty-printing)
  python3 -c 'import json,sys
try: d=json.load(sys.stdin)
except Exception: print(""); raise SystemExit
name=sys.argv[1]
def walk(o):
    if isinstance(o,dict):
        v=o.get(name)
        if isinstance(v,str): return v
        for x in o.values():
            r=walk(x)
            if r: return r
    elif isinstance(o,list):
        for x in o:
            r=walk(x)
            if r: return r
    return ""
print(walk(d))' "$1"
}
