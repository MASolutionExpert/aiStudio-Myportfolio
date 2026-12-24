#!/usr/bin/env bash
# Full install/update/backup/restore/uninstall smoke test on a disposable runner.
set -Eeuo pipefail

: "${TAG:?candidate release tag is required}"
: "${GITHUB_REPOSITORY:?repository name is required}"
BASE_TAG="${BASE_TAG:-v0.6.0-rc.3}"
DOMAIN="portfolio.test"
PORT="43127"
CLI_URL="https://raw.githubusercontent.com/${GITHUB_REPOSITORY}/${COMMIT_SHA}/scripts/portfolio.sh"

echo "==> Mapping ${DOMAIN} to the disposable runner"
echo "127.0.0.1 ${DOMAIN}" | sudo tee -a /etc/hosts >/dev/null

echo "==> Installing baseline release ${BASE_TAG}"
sudo env PORTFOLIO_CLI_URL="${CLI_URL}" bash install.sh \
  --domain="${DOMAIN}" --port="${PORT}" --no-tls --unattended \
  --release="${BASE_TAG}" --admin-user=ci-admin \
  --admin-email=ci-admin@example.invalid \
  --admin-password='CI-only-Temporary-Password-Not-For-Production-2026'

assert_status_ready(){
  local output
  output="$(sudo portfolio status)"
  printf '%s\\n' "$output"
  printf '%s\\n' "$output" | grep -Eq 'readiness[[:space:]]*:[[:space:]]*\\{"status":"ready"'
}

assert_status_ready
sudo portfolio doctor
curl --fail --silent --show-error --resolve "${DOMAIN}:80:127.0.0.1" \
  "http://${DOMAIN}/api/readyz" | grep -q '"status":"ready"'

echo "==> Updating to tested candidate ${TAG}"
sudo portfolio update --release="${TAG}"
sudo portfolio version | grep -F "installed release: ${TAG}"
assert_status_ready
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
[ ! -e /opt/portfolio ]
[ -d /var/lib/portfolio ]
[ -f /etc/portfolio/portfolio.env ]

echo "==> Confirmed purge of the retained data and configuration"
sudo bash scripts/portfolio.sh uninstall --yes --purge
[ ! -e /opt/portfolio ]
[ ! -e /var/lib/portfolio ]
[ ! -e /etc/portfolio ]

echo "PASS: clean-host install, update, backup, restore, uninstall and purge"
