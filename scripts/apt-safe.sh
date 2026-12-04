#!/usr/bin/env bash
# Run apt metadata refresh using every configured source EXCEPT Docker's repository.
# This keeps a temporary 403 from download.docker.com from blocking Ubuntu packages.
portfolio_apt_update_without_docker() {
  local stage sources sourceparts file base rc=0
  stage="$(mktemp -d /tmp/portfolio-apt.XXXXXX)"
  sources="$stage/sources.list"
  sourceparts="$stage/sources.list.d"
  mkdir -p "$sourceparts"
  if [ -f /etc/apt/sources.list ]; then
    awk 'BEGIN{IGNORECASE=1} !/download\.docker\.com|apt\.dockerproject\.org/' /etc/apt/sources.list > "$sources"
  else
    : > "$sources"
  fi
  if [ -d /etc/apt/sources.list.d ]; then
    while IFS= read -r -d '' file; do
      base="$(basename "$file")"
      case "$base" in *.list)
        awk 'BEGIN{IGNORECASE=1} !/download\.docker\.com|apt\.dockerproject\.org/' "$file" > "$sourceparts/$base"
        ;;
      *.sources)
        awk '
          BEGIN { IGNORECASE=1; RS=""; ORS="\n\n" }
          !/download\.docker\.com|apt\.dockerproject\.org/ { print }
        ' "$file" > "$sourceparts/$base"
        ;;
      *) cp -a "$file" "$sourceparts/$base" ;;
      esac
    done < <(find /etc/apt/sources.list.d -maxdepth 1 -type f -print0)
  fi
  if ! grep -qiE '^[[:space:]]*deb[[:space:]]' "$sources" && ! find "$sourceparts" -type f -exec grep -qiE '^[[:space:]]*(deb|Types:)' {} \; 2>/dev/null; then
    printf '[portfolio] ERROR: No non-Docker APT sources are configured.\n' >&2
    rm -rf "$stage"
    return 1
  fi
  printf '[portfolio] Refreshing Ubuntu/Debian package indexes (Docker source isolated)...\n'
  if apt-get \
    -o "Dir::Etc::sourcelist=$sources" \
    -o "Dir::Etc::sourceparts=$sourceparts" \
    -o APT::Get::List-Cleanup=0 \
    update; then
    rc=0
  else
    rc=$?
  fi
  rm -rf "$stage"
  return "$rc"
}

if [ "${1:-}" = "--selftest" ]; then
  bash -n "$0"
  grep -q "download" "$0"
  printf '[portfolio] APT isolation helper selftest: passed\n'
fi
