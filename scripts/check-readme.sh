#!/usr/bin/env bash
# Extract every ```bash fenced block from the docs and syntax-check it with `bash -n`.
#
# Why this exists: the README bootstrap used `read -rs "GH?prompt: "` (bash rejects it at
# runtime: "not a valid identifier"; that syntax belongs to ${VAR?word}), a credential
# helper containing `!` (interactive shells history-expand it: "event not found") and a raw
# file URL without an Authorization header (private repos answer 404, not 401). All three
# passed `bash -n` and still broke on the owner's server, so this checker enforces rules
# about MEANING, not just grammar.
set -uo pipefail

FILES=("$@")
if [ ${#FILES[@]} -eq 0 ]; then
  FILES=(README.md .github/workflows/_none.md AGENTS.md)
fi

TMP="$(mktemp -d)"
trap 'rm -f "$TMP"/*.sh' EXIT
FAIL=0
CHECKED=0

extract_blocks() { # extract_blocks SOURCE_FILE OUTPUT_PREFIX
  local src="$1" out="$2" inside=0 idx=0 lang
  : > "$TMP/$out.0"
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      '```bash'|'```sh'|'``` console'|'```shell')
        inside=1; idx=$((idx+1)); : > "$TMP/$out.$idx"; continue ;;
      '```')
        if [ "$inside" -eq 1 ]; then inside=0; continue; fi ;;
    esac
    if [ "$inside" -eq 1 ]; then printf '%s\n' "$line" >> "$TMP/$out.$idx"; fi
  done < "$src"
}

for f in "${FILES[@]}"; do
  [ -r "$f" ] || { printf '\e[31m✗\e[m unreadable input: %s\n' "$f"; FAIL=1; continue; }
  base="$(basename "$f" | tr -c 'a-zA-Z0-9' '_')"
  extract_blocks "$f" "$base"
  for block in "$TMP/$base".*; do
    [ -s "$block" ] || continue
    # Skip blocks that are output transcripts or placeholders, not commands.
    if grep -qE '^\s*(\$ |# *$|\[output\]|root@)' "$block"; then :; fi
    CHECKED=$((CHECKED+1))
    # R1: `read` must not use ${VAR?prompt} syntax (invalid identifier at runtime).
    if grep -nE '\bread\b[^|;]*["'"'"'][A-Za-z_][A-Za-z0-9_]*\?' "$block" >/dev/null 2>&1; then
      printf '\e[31m✗\e[0m %s : `read "NAME?text"` is not valid syntax (use: read -r -p "text" NAME)\n' "$f"
      grep -nE '\bread\b[^|;]*["'"'"'][A-Za-z_][A-Za-z0-9_]*\?' "$block" | sed 's/^/   | /'
      FAIL=1
    fi
    # R2: `!` inside double quotes triggers history expansion in interactive shells.
    if grep -nE '"[^"]*![A-Za-z{$]' "$block" >/dev/null 2>&1; then
      printf '\e[31m✗\e[0m %s : "!" inside double quotes breaks interactive history expansion\n' "$f"
      grep -nE '"[^"]*![A-Za-z{$]' "$block" | sed 's/^/   | /' | head -n 4
      FAIL=1
    fi
    # R3: private repos need an Authorization header on raw.githubusercontent URLs.
    # Skip if block contains '# public-repo-ok' marker for public repositories.
    if grep -q 'raw.githubusercontent.com' "$block" && ! grep -q 'Authorization' "$block"; then
      if grep -q '# public-repo-ok' "$block"; then
        : # OK: public repo, no auth needed
      else
        printf '\e[31m✗\e[0m %s : raw.githubusercontent.com without an Authorization header (private repo -> 404)\n' "$f"
        grep -n 'raw.githubusercontent.com' "$block" | sed 's/^/   | /'
        FAIL=1
      fi
    fi
    # R4: never document a credential-bearing clone URL (it persists in .git/config).
    if grep -nE 'https://[A-Za-z0-9_.-]+:[^ ]*@' "$block" >/dev/null 2>&1; then
      printf '\e[31m✗\e[0m %s : clone URL with embedded credentials leaks the token into .git/config\n' "$f"
      grep -nE 'https://[A-Za-z0-9_.-]+:[^ ]*@' "$block" | sed 's/^/   | /'
      FAIL=1
    fi
    if ! err="$(bash -n "$block" 2>&1)"; then
      printf '\e[31m✗\e[0m %s : invalid bash in a fenced block\n' "$f"
      printf '   %s\n' "$err"
      sed 's/^/   | /' "$block" | head -n 12
      FAIL=1
    else
      printf '\e[32m✓\e[0m %s : block %s parses\n' "$f" "${block##*.}"
    fi
  done
done

if [ "$CHECKED" -eq 0 ]; then
  echo "no bash blocks found — did the docs change format?"
  exit 1
fi
[ "$FAIL" -eq 0 ] || { echo "README/AGENTS contain commands bash cannot parse"; exit 1; }
echo "all $CHECKED documentation blocks parse"
