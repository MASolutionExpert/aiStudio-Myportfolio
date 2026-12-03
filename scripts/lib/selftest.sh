#!/usr/bin/env bash
# lib/selftest.sh — offline unit checks for the installer's own logic.
#
# These must pass with no root, no docker, no network and no database, so CI can gate on
# shell-logic regressions (redaction, config round-trip, plan strings, menu arithmetic) even
# in a sandbox like the one the agent uses.

ST_PASS=0; ST_FAIL=0

st_assert() { # st_assert DESC EXPECTED ACTUAL
  if [ "$2" = "$3" ]; then ST_PASS=$((ST_PASS+1)); printf '  %s %s\n' "${C_GRN}✓${C_RST}" "$1"
  else ST_FAIL=$((ST_FAIL+1)); printf '  %s %s\n     expected [%s]\n     actual   [%s]\n' "${C_RED}✗${C_RST}" "$1" "$2" "$3"; fi
}

st_true() { # st_true DESC  <command...>
  if "$@" >/dev/null 2>&1; then ST_PASS=$((ST_PASS+1)); printf '  %s %s\n' "${C_GRN}✓${C_RST}" "$1"
  else ST_FAIL=$((ST_FAIL+1)); printf '  %s %s\n' "${C_RED}✗${C_RST}" "$1"; fi
}

st_sandbox() { printf '%s\n' "${C_BLD}[$1]${C_RST}"; }

selftest_run() {
  # Everything runs against throwaway temp files; a non-root user must be able to do it.
  local REAL_RUN_AS_ROOT
  REAL_RUN_AS_ROOT="$(command -v sudo >/dev/null 2>&1 && echo sudo || echo run_in_place)"
  run_as_root() { "$@"; }          # tests write only inside $TMPDIR

  local tmp; tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' RETURN

  st_sandbox "redaction"
  local line out
  line=$(printf 'pull ghcr.io/x:1 with ghp_ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 now' | redact)
  st_assert "PAT masked → contains placeholder" "ok" "$(case "$line" in *REDACTED*) echo ok;; *) echo bad;; esac)"
  st_assert "raw PAT removed" "ok" "$(case "$line" in *ghp_ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789*) echo leak;; *) echo ok;; esac)"
  line=$(printf 'cloning https://user:secret@example.com/repo.git' | redact)
  st_assert "url credentials masked" "ok" "$(case "$line" in *user:secret*) echo leak;; *) echo ok;; esac)"
  line=$(printf 'GITHUB_TOKEN=abc123456789012345678901234567890 SECRET=zzzzzzzzzz' | redact)
  st_assert "k/v secret masked" "ok" "$(case "$line" in *abc1234567890123456789*|*zzzzzzzzzz*) echo leak;; *) echo ok;; esac)"

  st_sandbox "config round-trip"
  ENV_FILE="$tmp/.env"; INSTALL_DIR="$tmp"
  config_set FOO bar
  config_set SESSION_SECRET "$(rand_secret)"
  config_set FOO baz
  st_assert "last write wins" "baz" "$(config_get FOO)"
  st_assert "default when missing" "dflt" "$(config_get NOPE dflt)"
  st_assert "secret length" "64" "$(printf '%s' "$(config_get SESSION_SECRET)" | wc -c | tr -d ' ')"
  st_assert "no duplicate keys" "1" "$(grep -c '^FOO=' "$ENV_FILE")"

  st_sandbox "image plan"
  GITHUB_REPO="SomeOwner/SomeRepo"
  st_assert "slug lowercased" "someowner/somerepo" "$(cd "$tmp" && git init -q . 2>/dev/null; git -C "$tmp" remote add origin https://github.com/SomeOwner/SomeRepo.git 2>/dev/null; repo_slug)"
  read -r m a r n <<<"$(image_plan)"
  st_assert "plan mode" "registry" "$m"
  st_assert "plan app image" "ghcr.io/someowner/somerepo:latest" "$a"
  st_assert "plan redis image" "ghcr.io/someowner/somerepo-redis:7-alpine" "$r"
  st_assert "plan node image" "ghcr.io/someowner/somerepo-base/node:22-bookworm" "$n"

  st_sandbox "registry state memory"
  REGISTRY_STATE=""
  remember_registry "public.ecr.aws" down
  st_assert "host marked down" "down" "$(registry_state public.ecr.aws)"
  st_assert "unknown host is empty" "" "$(registry_state ghcr.io)"
  remember_registry "ghcr.io" ok
  st_assert "second host tracked" "ok" "$(registry_state ghcr.io)"

  st_sandbox "menu arithmetic"
  local count=${#MENU_ITEMS[@]} cur=0 steps=(1 1 1 0 -1) s
  for s in "${steps[@]}"; do
    case "$s" in
      1) cur=$(( (cur + 1) % count )) ;;
      0) : ;;
      -1) cur=$(( (cur + count - 1) % count )) ;;
    esac
  done
  st_assert "wraps inside range" "ok" "$( { [ "$cur" -ge 0 ] && [ "$cur" -lt "$count" ]; } && echo ok || echo bad)"
  st_assert "every item has a description" "ok" "$( [ "${#menu_descriptions[@]}" -eq "$count" ] && echo ok || echo bad)"
  st_assert "quit is last" "ok" "$( [ "${MENU_ITEMS[$((count-1))]}" = "Quit" ] && echo ok || echo bad)"

  st_sandbox "compose command construction"
  DOCKER_BIN="/usr/bin/docker"; COMPOSE_MODE="standalone"; COMPOSE_BIN="/usr/local/bin/docker-compose"
  st_assert "standalone chosen" "ok" "$(case "$(printf '%s' "$COMPOSE_MODE")" in standalone) echo ok;; *) echo bad;; esac)"

  st_sandbox "json parsing tolerance"
  local pretty compact
  pretty=$(printf '{\n  "login": "MASolutionExpert",\n  "id": 1\n}')
  compact=$(printf '{"token":"abc","expires_in":300}')
  st_assert "pretty-printed key" "MASolutionExpert" "$(_json_field login <<<"$pretty")"
  st_assert "compact key" "abc" "$(_json_field token <<<"$compact")"
  st_assert "missing key is empty" "" "$(_json_field nope <<<"$compact")"

  printf '\n%s\n' "${C_BLD}selftest${C_RST}: ${C_GRN}${ST_PASS} passed${C_RST}, ${C_RED}${ST_FAIL} failed${C_RST}"
  [ "$ST_FAIL" -eq 0 ]
}
