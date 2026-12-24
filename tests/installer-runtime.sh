#!/usr/bin/env bash
# Full install/update/backup/restore/uninstall smoke test on a disposable runner.
set -Eeuo pipefail

: "${TAG:?candidate release tag is required}"
: "${GITHUB_REPOSITORY:?repository name is required}"
BASE_TAG="${BASE_TAG:-v0.6.0}"
: "${PACK_DIR:?directory with the freshly built runtime packs is required}"
ADMIN_PASSWORD='CI-only-Temporary-Password-Not-For-Production-2026'
# The candidate is not published yet: serve it to the updater from disk.
LOCAL_RELEASES="$(mktemp -d)"
mkdir -p "$LOCAL_RELEASES/$TAG"
cp "$PACK_DIR"/portfolio-server-"$TAG"-* "$LOCAL_RELEASES/$TAG/"
DOMAIN="portfolio.test"
PORT="43127"
CLI_URL="file://$PWD/scripts/portfolio.sh"

echo "==> Mapping ${DOMAIN} to the disposable runner"
echo "127.0.0.1 ${DOMAIN}" | sudo tee -a /etc/hosts >/dev/null

echo "==> Installing baseline release ${BASE_TAG}"
sudo env PORTFOLIO_CLI_URL="${CLI_URL}" bash install.sh \
  --domain="${DOMAIN}" --port="${PORT}" --no-tls --unattended \
  --release="${BASE_TAG}" --admin-user=ci-admin \
  --admin-email=ci-admin@example.invalid \
  --admin-password="${ADMIN_PASSWORD}"

assert_status_ready(){
  local output
  output="$(sudo portfolio status)"
  printf '%s\n' "$output"
  printf '%s\n' "$output" | grep -Eq 'readiness[[:space:]]*:[[:space:]]*\{"status":"ready"'
}

assert_login(){
  curl --fail --silent --show-error --resolve "${DOMAIN}:80:127.0.0.1" \
    -H "Origin: http://${DOMAIN}" -H 'Content-Type: application/json' \
    --data "{\"identifier\":\"ci-admin\",\"password\":\"${ADMIN_PASSWORD}\"}" \
    "http://${DOMAIN}/api/admin/auth/login" | grep -q '"ok":true'
}

assert_status_ready
assert_login
sudo portfolio doctor
curl --fail --silent --show-error --resolve "${DOMAIN}:80:127.0.0.1" \
  "http://${DOMAIN}/api/readyz" | grep -q '"status":"ready"'

echo "==> Updating to tested candidate ${TAG}"
sudo env PORTFOLIO_DOWNLOAD="file://${LOCAL_RELEASES}" portfolio update --release="${TAG}"
sudo portfolio version | grep -F "installed release: ${TAG}"
assert_status_ready
assert_login
sudo portfolio doctor
curl --fail --silent --show-error --resolve "${DOMAIN}:80:127.0.0.1" \
  "http://${DOMAIN}/api/readyz" | grep -q '"status":"ready"'

echo "==> Creating and restoring a real on-host backup"
sudo portfolio backup
backup="$(sudo find /var/lib/portfolio/backups -maxdepth 1 -type f \
  -name 'portfolio-backup-*.tar.gz' -printf '%T@ %p\n' | sort -nr | head -n1 | cut -d' ' -f2-)"
[ -n "${backup}" ] && [ -s "${backup}" ] && [ -s "${backup}.sha256" ]
sudo portfolio restore "${backup}"
sudo portfolio doctor
curl --fail --silent --show-error --resolve "${DOMAIN}:80:127.0.0.1" \
  "http://${DOMAIN}/api/readyz" | grep -q '"status":"ready"'

echo "==> Uninstalling while preserving data and configuration"
sudo portfolio uninstall --yes
sudo test ! -e /opt/portfolio
sudo test -d /var/lib/portfolio
sudo test -f /etc/portfolio/portfolio.env

echo "==> Reinstalling over the kept data with the one-line installer"
sudo env PORTFOLIO_CLI_URL="${CLI_URL}" PORTFOLIO_DOWNLOAD="file://${LOCAL_RELEASES}" \
  bash install.sh --unattended --release="${TAG}"
assert_status_ready
assert_login
curl --fail --silent --show-error --resolve "${DOMAIN}:80:127.0.0.1" -D - -o /dev/null \
  "http://${DOMAIN}/" | grep -qi "script-src 'self' 'unsafe-inline'"
echo "==> Running the one-line installer again updates in place"
sudo env PORTFOLIO_CLI_URL="${CLI_URL}" PORTFOLIO_DOWNLOAD="file://${LOCAL_RELEASES}" \
  bash install.sh --release="${TAG}"
assert_status_ready
sudo portfolio uninstall --yes

echo "==> Confirmed purge of the retained data and configuration"
sudo bash scripts/portfolio.sh uninstall --yes --purge
sudo test ! -e /opt/portfolio
sudo test ! -e /var/lib/portfolio
sudo test ! -e /etc/portfolio

echo "PASS: clean-host install, update, backup, restore, uninstall and purge"
