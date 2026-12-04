#!/usr/bin/env bash
# Refresh APT metadata without allowing a broken third-party Docker mirror to block
# Ubuntu/Debian package installation. Original APT configuration is never modified.
portfolio_apt_update_without_docker() {
  local stage sources sourceparts file base rc=0 apt_root="${PORTFOLIO_APT_CONFIG_ROOT:-/etc/apt}"
  stage="$(mktemp -d /tmp/portfolio-apt.XXXXXX)"
  sources="$stage/sources.list"
  sourceparts="$stage/sources.list.d"
  mkdir -p "$sourceparts"
  if [ -f "$apt_root/sources.list" ]; then
    awk 'tolower($0) !~ /download\.docker\.com|apt\.dockerproject\.org/' "$apt_root/sources.list" > "$sources"
  else
    : > "$sources"
  fi
  if [ -d "$apt_root/sources.list.d" ]; then
    while IFS= read -r -d '' file; do
      base="$(basename "$file")"
      case "$base" in
        *.list)
          awk 'tolower($0) !~ /download\.docker\.com|apt\.dockerproject\.org/' "$file" > "$sourceparts/$base"
          ;;
        *.sources)
          awk '
            BEGIN { RS=""; ORS="\n\n" }
            tolower($0) !~ /download\.docker\.com|apt\.dockerproject\.org/ { print }
          ' "$file" > "$sourceparts/$base"
          ;;
        *)
          cp -a "$file" "$sourceparts/$base"
          ;;
      esac
    done < <(find "$apt_root/sources.list.d" -maxdepth 1 -type f -print0)
  fi
  if ! grep -qiE '^[[:space:]]*deb[[:space:]]' "$sources" && ! grep -RqiE '^[[:space:]]*(deb|Types:)' "$sourceparts" 2>/dev/null; then
    printf '[portfolio] ERROR: No non-Docker APT sources are configured.\n' >&2
    rm -rf "$stage"
    return 1
  fi
  printf '[portfolio] Refreshing Ubuntu/Debian package indexes (Docker source isolated)...\n'
  if apt-get -o "Dir::Etc::sourcelist=$sources" -o "Dir::Etc::sourceparts=$sourceparts" -o APT::Get::List-Cleanup=0 update; then
    rc=0
  else
    rc=$?
  fi
  rm -rf "$stage"
  return "$rc"
}

if [ "${1:-}" = "--selftest" ]; then
  set -e
  bash -n "$0"
  test_root="$(mktemp -d /tmp/portfolio-apt-selftest.XXXXXX)"
  mkdir -p "$test_root/etc/sources.list.d" "$test_root/mock-bin"
  cat > "$test_root/etc/sources.list" <<'SOURCES'
deb http://archive.ubuntu.com/ubuntu jammy main universe
deb https://download.docker.com/linux/ubuntu jammy stable
SOURCES
  cat > "$test_root/etc/sources.list.d/ubuntu.sources" <<'SOURCES'
Types: deb
URIs: http://archive.ubuntu.com/ubuntu
Suites: jammy jammy-updates
Components: main universe
SOURCES
  cat > "$test_root/etc/sources.list.d/docker.list" <<'SOURCES'
deb https://download.docker.com/linux/ubuntu jammy stable
SOURCES
  cat > "$test_root/etc/sources.list.d/docker.sources" <<'SOURCES'
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: jammy stable
Components: stable
SOURCES
  cat > "$test_root/mock-bin/apt-get" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
src=""; parts=""
for arg in "$@"; do
  case "$arg" in
    Dir::Etc::sourcelist=*) src="${arg#*=}" ;;
    Dir::Etc::sourceparts=*) parts="${arg#*=}" ;;
  esac
done
grep -q 'archive.ubuntu.com' "$src"
! grep -Rqi 'download.docker.com' "$src" "$parts"
touch "$PORTFOLIO_APT_TEST_MARKER"
MOCK
  chmod 0755 "$test_root/mock-bin/apt-get"
  export PORTFOLIO_APT_CONFIG_ROOT="$test_root/etc"
  export PORTFOLIO_APT_TEST_MARKER="$test_root/passed"
  PATH="$test_root/mock-bin:$PATH"
  export PATH
  portfolio_apt_update_without_docker
  test -f "$PORTFOLIO_APT_TEST_MARKER"
  rm -rf "$test_root"
  printf '[portfolio] APT isolation selftest (Ubuntu + Docker .list/.sources): passed\n'
fi
