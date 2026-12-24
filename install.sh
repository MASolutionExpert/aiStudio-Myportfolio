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
REF="${PORTFOLIO_REF:-main}"
CLI_URL="${PORTFOLIO_CLI_URL:-$RAW/$REF/scripts/portfolio.sh}"
VERSION="2.0.0"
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
  --email=ADDRESS          certificate contact email
  --admin-user=NAME        first administrator user name (default admin)
  --admin-email=ADDRESS    first administrator email address
  --admin-password=SECRET  first administrator password
  --port=PORT              local application port (default 3000)
  --channel=candidate|stable    release line to install (default stable)
  --release=TAG            install one exact release tag
  --no-tls                 serve plain HTTP only
  --unattended             never ask a question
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
  check "the bootstrap parses" "bash -n \"$SELF_DIR/install.sh\""
  check "curl is installed" "command -v curl"
  check "tar is installed" "command -v tar"
  check "sha256sum is installed" "command -v sha256sum"
  if [ -f "$SELF_DIR/scripts/portfolio.sh" ]; then
    check "the CLI is in the repository" "true"
    check "the CLI parses" "bash -n \"$SELF_DIR/scripts/portfolio.sh\""
    check "the CLI answers --version" "bash \"$SELF_DIR/scripts/portfolio.sh\" --version | grep -q 'portfolio'"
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
  --version) printf 'portfolio installer %s (runtime pack deployment)\n' "$VERSION"; exit 0 ;;
  selftest) selftest; exit $? ;;
esac

if [ "$(id -u)" -ne 0 ]; then
  printf 'This installer needs root. Run:\n\n  curl -fsSL %s/main/install.sh | sudo bash\n\n' "$RAW" >&2
  exit 1
fi

command -v curl >/dev/null 2>&1 || { printf 'curl is required to download the deployment CLI\n' >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
printf '==> downloading the deployment CLI\n'
curl -fsSL --retry 3 --retry-delay 2 --connect-timeout 20 -o "$tmp/portfolio.sh" "$CLI_URL" \
  || { printf 'could not download %s\n' "$CLI_URL" >&2; exit 1; }
chmod 0755 "$tmp/portfolio.sh"
printf '==> starting\n'
# the same command installs a new server and updates an existing one
channel=()
[ "$REF" = "main" ] || channel=(--channel=candidate)
if [ -e /opt/portfolio/current ]; then
  # keep the installed management command in step with this one
  install -m 0755 "$tmp/portfolio.sh" /opt/portfolio/bin/portfolio
  bash "$tmp/portfolio.sh" update "${channel[@]}" "$@"
else
  bash "$tmp/portfolio.sh" install "${channel[@]}" "$@"
fi
