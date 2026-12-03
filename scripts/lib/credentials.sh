#!/usr/bin/env bash
# lib/credentials.sh — one GitHub token, asked once, stored once, never echoed.
#
# Storage: /etc/portfolio/credentials  (root:root, 0600)
#   * it is OUTSIDE the repository directory, so `git clean/reset`, repo re-clones and
#     file permission fixes can never copy it into the app or leak it into an image
#   * it is not a shell profile file, so it never ends up in a child process listing by
#     accident, and it is not world-readable like /opt/portfolio/.env would be
#   * systemd-style /etc/<app>/credentials is the conventional host-secret location and is
#     covered by the backup script only when the operator asks for it
#
# Priority order used by token_load():
#   1. GH_TOKEN / GITHUB_TOKEN already exported (ephemeral, never written to disk)
#   2. /etc/portfolio/credentials (persisted by token_store)
#   3. GHCR_TOKEN in the app .env (legacy installs)
#   4. `gh auth token` (developers who have the gh CLI signed in)

CREDENTIALS_DIR="/etc/portfolio"
CREDENTIALS_FILE="$CREDENTIALS_DIR/credentials"

token_store() { # token_store TOKEN  — 0600 file; never logs the value
  local token="${1:?token_store needs a token}"
  run_as_root mkdir -p "$CREDENTIALS_DIR"
  run_as_root chmod 700 "$CREDENTIALS_DIR"
  # Written through tee stdin: the secret is never an argv element (invisible to `ps`).
  printf 'GH_TOKEN=%s\nSAVED_AT=%s\n' "$token" "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" \
    | run_as_root tee "$CREDENTIALS_FILE" >/dev/null
  run_as_root chown root:root "$CREDENTIALS_FILE" 2>/dev/null || true
  run_as_root chmod 600 "$CREDENTIALS_FILE"
  ok "Token stored in $CREDENTIALS_FILE (root:root 0600)."
}

token_persist_if_missing() {
  # Cache the token for future runs when it only lived in the environment (the one-line
  # bootstrap exports GH_TOKEN). Validated first, so a bad token is never written to disk.
  local t
  t="$(token_load || true)"
  [ -n "$t" ] || return 0
  if [ -r "$CREDENTIALS_FILE" ] && grep -q '^GH_TOKEN=' "$CREDENTIALS_FILE" 2>/dev/null; then
    return 0
  fi
  if token_validate "$t"; then
    token_store "$t"
    ok "Token cached for future runs (nothing more to type)."
  else
    warn "Token could not be verified; nothing stored."
    return 1
  fi
  return 0
}

token_forget() {
  if [ -f "$CREDENTIALS_FILE" ]; then
    # Best effort overwrite so a deleted secret is not trivially recoverable.
    run_as_root sh -c "if command -v shred >/dev/null 2>&1; then shred -u -n 3 '$CREDENTIALS_FILE'; else rm -f '$CREDENTIALS_FILE'; fi" 2>/dev/null \
      || run_as_root rm -f "$CREDENTIALS_FILE"
    ok "Stored token removed."
  else
    info "No stored token."
  fi
}

token_load() { # prints the token, or returns 1
  local t=""
  [ -n "${GH_TOKEN:-}" ] && { printf '%s' "$GH_TOKEN"; return 0; }
  [ -n "${GITHUB_TOKEN:-}" ] && { printf '%s' "$GITHUB_TOKEN"; return 0; }
  if [ -r "$CREDENTIALS_FILE" ]; then
    t="$(grep -m1 '^GH_TOKEN=' "$CREDENTIALS_FILE" 2>/dev/null | cut -d= -f2-)"
    [ -n "$t" ] && { printf '%s' "$t"; return 0; }
  fi
  if command -v env_get >/dev/null 2>&1; then
    t="$(env_get GHCR_TOKEN "")"; [ -n "$t" ] && { printf '%s' "$t"; return 0; }
  fi
  if command -v gh >/dev/null 2>&1; then
    t="$(gh auth token 2>/dev/null || true)"; [ -n "$t" ] && { printf '%s' "$t"; return 0; }
  fi
  return 1
}

token_ask() { # token_ask — hidden prompt, verify, store; returns 0 with a usable token
  local attempt=1 token=""
  if [ "${ASK_YES:-0}" -eq 1 ] && [ "$(tty_dev)" = "-" ]; then
    die "Non-interactive run with no terminal: export GH_TOKEN (or put GHCR_TOKEN in $ENV_FILE) first."
  fi
  while :; do
    printf '%s' "${C_YEL}GitHub token is required (hidden input — it is never shown, never written to a log, and stored 0600).${C_RST}"$'\n'
    hint "Needed scopes: Contents: Read-only (repository) and Packages: Read (registry image)."
    hint "Create one at github.com -> your avatar -> Settings -> Developer settings ->"
    hint "Personal access tokens -> Fine-grained tokens -> Generate new token."
    ui_secret token "Token (paste and press Enter, blank to abort): " || token=""
    if [ -z "$token" ]; then
      warn "No token supplied."
      return 1
    fi
    if token_validate "$token"; then
      token_store "$token"
      return 0
    fi
    attempt=$((attempt+1))
    [ "$attempt" -gt 3 ] && { err "Three failed attempts. Check the token scopes and try again."; return 1; }
    warn "That token did not work. Nothing was stored."
  done
}

token_validate() { # token_validate TOKEN — three checks, with a precise reason
  local token="${1:?}" login
  # 1) authenticates at all
  login="$(curl -s --max-time 15 -H "Authorization: Bearer ${token}" https://api.github.com/user 2>/dev/null \
    | python3 -c 'import json,sys
try: print((json.load(sys.stdin) or {}).get("login",""))
except Exception: print("")' 2>/dev/null)"
  if [ -z "$login" ]; then
    err "Token rejected by github.com (expired, revoked, or IP-restricted)."
    return 1
  fi
  GITHUB_LOGIN="$login"
  ok "Authenticated as ${C_BOLD}${login}${C_RST}."

  # 2) can read the (private) repository
  if ! curl -s --max-time 15 -o /dev/null -H "Authorization: Bearer ${token}" \
       "https://api.github.com/repos/${GITHUB_REPO:-MASolutionExpert/aiStudio-Myportfolio}" | grep -q . \
     || [ "$(curl -s -o /dev/null -w '%{http_code}' --max-time 15 -H "Authorization: Bearer ${token}" \
        https://api.github.com/repos/${GITHUB_REPO:-MASolutionExpert/aiStudio-Myportfolio})" != "200" ]; then
    err "This token cannot read the repository (grant Contents: Read-only)."
    return 1
  fi

  # 3) can pull the private container package
  _check_registry_scope "${token}" "$login" || return 1
  return 0
}

_check_registry_scope() {
  local token="$1" login="$2" repo="${3:-${GITHUB_REPO_SLUG:-massolutionexpert/aistudio-myportfolio}}" tok
  tok="$(curl -s --max-time 20 -u "${login}:${token}" \
        "https://ghcr.io/token?service=ghcr.io&scope=repository:${repo}:pull" 2>/dev/null \
        | python3 -c 'import json,sys
try: print((json.load(sys.stdin) or {}).get("token",""))
except Exception: print("")' 2>/dev/null)"
  if [ -z "$tok" ]; then
    err "The token cannot obtain a ghcr.io pull credential — grant it Packages: Read."
    return 1
  fi
  local code
  code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 20 -H "Authorization: Bearer ${tok}" \
      -H 'Accept: application/vnd.oci.image.index.v1+json,application/vnd.docker.distribution.manifest.list.v2+json,application/vnd.docker.distribution.manifest.v2+json,application/vnd.oci.image.manifest.v1+json' \
      "https://ghcr.io/v2/${repo}/manifests/latest")"
  case "$code" in
    200) ok "Registry access verified: ghcr.io/${repo}:latest is pullable." ;;
    401) err "ghcr.io refused this token — it lacks Packages: Read." ; return 1 ;;
    404) warn "ghcr.io accepted the token but has no :latest yet (fine before the first CI build)." ;;
    *)   warn "Unexpected registry answer ($code). Continuing; the pull will tell us the truth." ;;
  esac
  return 0
}

credentials_summary() {
  local t where=""
  if [ -n "${GH_TOKEN:-}${GITHUB_TOKEN:-}" ]; then where="from the environment (not stored)"; fi
  if [ -z "$where" ] && [ -r "$CREDENTIALS_FILE" ]; then
    where="stored: $(grep -m1 '^SAVED_AT=' "$CREDENTIALS_FILE" 2>/dev/null | cut -d= -f2-) ($(stat -c '%A %U:%G' "$CREDENTIALS_FILE" 2>/dev/null))"
  fi
  if [ -z "$where" ]; then echo "no token available"; return 0; fi
  t="$(token_load || true)"
  printf 'token %s… (%d chars, %s)\n' "${t:0:4}" "${#t}" "$where"
}
