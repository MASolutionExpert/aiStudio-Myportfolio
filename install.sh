#!/usr/bin/env bash
# install.sh - the one command installation of the Portfolio & Lightweight CMS.
#
#   curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/install.sh | sudo bash
#
# This bootstrap only downloads the deployment CLI (scripts/portfolio.sh) and
# hands over to it. The CLI installs a prebuilt runtime pack that CI publishes
# as a GitHub Release: the application, its Node.js runtime and a SHA-256
# manifest. The server needs no Docker, no Node.js and no npm.

set -Eeuo pipefail

REPO="${PORTFOLIO_REPO:-MASolutionExpert/aiStudio-Myportfolio}"
RAW="https://raw.githubusercontent.com/$REPO"
API="https://api.github.com/repos/$REPO"
VERSION="2.1.0"
CLI_REF=""
CLI_CHANNEL="candidate"
for arg in "$@"; do
  case "$arg" in
    --release=*) CLI_REF="${arg#*=}" ;;
    --channel=*) CLI_CHANNEL="${arg#*=}" ;;
  esac
done

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || pwd)"

usage(){
  cat <<'HELP'
portfolio installer - installs the Portfolio & Lightweight CMS on this server

  curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/install.sh | sudo bash

What it does:
  1. installs nginx and certbot (Ubuntu / Debian)
  2. creates the unprivileged system user 'portfolio' and the data directories
  3. downloads the runtime pack of the latest release and verifies its SHA-256
  4. writes /etc/portfolio/portfolio.env and the systemd unit
  5. applies the Prisma migrations, seeds the content and the first administrator
  6. starts the service and waits until /api/readyz answers
  7. configures nginx and requests a Let's Encrypt certificate

Options:
  --domain=NAME            public domain name (enables TLS)
  --email=ADDRESS          certificate contact address
  --admin-user=NAME        first administrator user name (default admin)
  --admin-password=SECRET  first administrator password
  --port=PORT              local application port (default 3000)
  --channel=candidate|stable    release line to install (default candidate)
  --release=TAG            install one exact release tag
  --no-tls                 serve plain HTTP only
  --unattended             never ask a question
  --yes                    confirm destructive operations in automation
  --help                   this text
  --version                the installer version

After the installation the server is managed with:
  portfolio status | update | logs | backup | restore | doctor | uninstall
HELP
}

selftest(){
  local failed=0
  check(){
    if eval "$2" >/dev/null 2>&1; then printf '  ok   %s\n' "$1";
    else printf '  FAIL %s\n' "$1"; failed=$((failed+1)); fi
  }
  printf '==> portfolio installer self test\n'
  check "the bootstrap parses" "bash -n \"\$0\""
  check "curl is installed" "command -v curl"
  check "tar is installed" "command -v tar"
  check "sha256sum is installed" "command -v sha256sum"
  if [ -f "$SELF_DIR/scripts/portfolio.sh" ]; then
    check "the CLI is in the repository" "true"
    check "the CLI parses" "bash -n \"$SELF_DIR/scripts/portfolio.sh\""
    check "the CLI answers --version" "bash \"$SELF_DIR/scripts/portfolio.sh\" --version | grep -q 'portfolio'"
  check "the bootstrap dispatches fresh installs" "grep -Fq 'install \"--release=\$CLI_REF\" \"\$@\"' \"\$SELF_DIR/install.sh\""
  check "the bootstrap refreshes the CLI before updates" "grep -Fq 'update \"--release=\$CLI_REF\" \"\$@\"' \"\$SELF_DIR/install.sh\""
    check "the CLI answers --help" "bash \"$SELF_DIR/scripts/portfolio.sh\" --help | grep -q 'portfolio install'"
    check "the CLI self test passes" "bash \"$SELF_DIR/scripts/portfolio.sh\" selftest"
  else
    printf '  skip the CLI checks (scripts/portfolio.sh is not next to this file)\n'
  fi
  if [ "$failed" -eq 0 ]; then
    printf '  ok   the self test passed\n'
    return 0
  fi
  printf '  %s self test checks failed\n' "$failed" >&2
  return 1
}

case "${1:-}" in
  --help|-h) usage; exit 0 ;;
  --version) printf 'portfolio installer %s (release-pinned deployment CLI)\n' "$VERSION"; exit 0 ;;
  selftest) selftest; exit $? ;;
esac

if [ "$(id -u)" -ne 0 ]; then
  printf 'This installer needs root. Run:\n\n  curl -fsSL %s/main/install.sh | sudo bash\n\n' "$RAW" >&2
  exit 1
fi

command -v curl >/dev/null 2>&1 || { printf 'curl is required to download the deployment CLI\n' >&2; exit 1; }

if [ -z "$CLI_REF" ]; then
  case "$CLI_CHANNEL" in
    stable)
      CLI_REF="$(curl -fsSL --retry 2 --connect-timeout 15 "$API/releases/latest" 2>/dev/null | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
      ;;
    candidate)
      CLI_REF="$(curl -fsSL --retry 2 --connect-timeout 15 "https://github.com/$REPO/releases.atom" 2>/dev/null | grep -o 'releases/tag/v[0-9][0-9.]*-rc\.[0-9][0-9]*' | head -n 1 | sed 's|.*/||')"
      ;;
    *) printf 'unknown release channel: %s\n' "$CLI_CHANNEL" >&2; exit 1 ;;
  esac
fi
if [ -z "$CLI_REF" ] && [ "$CLI_CHANNEL" = "stable" ]; then
  latest_url="$(curl -fsSL --retry 2 --connect-timeout 15 -o /dev/null -w '%{url_effective}' "https://github.com/$REPO/releases/latest" 2>/dev/null || true)"
  CLI_REF="${latest_url##*/tag/}"
  [ "$CLI_REF" != "$latest_url" ] || CLI_REF=""
fi
if [ -z "$CLI_REF" ] && [ "$CLI_CHANNEL" = "candidate" ]; then
  CLI_REF="$(curl -fsSL --retry 2 --connect-timeout 15 "$API/releases?per_page=100" 2>/dev/null | grep -o '"tag_name": *"v[0-9][0-9.]*-rc\.[0-9][0-9]*"' | head -n 1 | sed 's/.*"\([^"]*\)".*/\1/' || true)"
fi
[[ "$CLI_REF" =~ ^v[0-9]+\.[0-9]+\.[0-9]+(-rc\.[0-9]+)?$ ]] || {
  printf 'could not resolve a valid release tag for the deployment CLI\n' >&2
  exit 1
}
CLI_URL="${PORTFOLIO_CLI_URL:-$RAW/$CLI_REF/scripts/portfolio.sh}"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
printf '==> downloading the deployment CLI\n'
curl -fsSL --retry 3 --retry-delay 2 --connect-timeout 20 -o "$tmp/portfolio.sh" "$CLI_URL" \
  || { printf 'could not download %s\n' "$CLI_URL" >&2; exit 1; }
chmod 0755 "$tmp/portfolio.sh"
if [ -e /opt/portfolio/current ] || [ -f /etc/portfolio/portfolio.env ]; then
  printf '==> refreshing the deployment CLI and updating the existing installation\n'
  install -d -m 0755 /opt/portfolio/bin
  install -m 0755 "$tmp/portfolio.sh" /opt/portfolio/bin/portfolio
  ln -sfn /opt/portfolio/bin/portfolio /usr/local/bin/portfolio
  bash "$tmp/portfolio.sh" update "--release=$CLI_REF" "$@"
else
  printf '==> starting a fresh installation\n'
  bash "$tmp/portfolio.sh" install "--release=$CLI_REF" "$@"
fi
