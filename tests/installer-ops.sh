#!/usr/bin/env bash
# Isolated integration tests for backup/restore/uninstall operations.
set -Eeuo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEST_ROOT"' EXIT

export APP_ROOT="$TEST_ROOT/opt/portfolio"
export CONF_DIR="$TEST_ROOT/etc/portfolio"
export DATA_ROOT="$TEST_ROOT/var/lib/portfolio"
export SERVICE_USER="${SUDO_USER:-$(id -un)}"
export SERVICE_UNIT="$TEST_ROOT/systemd/portfolio.service"
export PORTFOLIO_BIN_LINK="$TEST_ROOT/usr/local/bin/portfolio"
export NGINX_AVAILABLE="$TEST_ROOT/nginx/sites-available/portfolio"
export NGINX_ENABLED="$TEST_ROOT/nginx/sites-enabled/portfolio"
export SYSTEMCTL_LOG="$TEST_ROOT/systemctl.log"
export HEALTH_TIMEOUT=1
export PORT=39991

mkdir -p "$TEST_ROOT/bin" "$CONF_DIR" "$DATA_ROOT/data/database" "$DATA_ROOT/data/storage" "$(dirname "$SERVICE_UNIT")"
cat > "$TEST_ROOT/bin/systemctl" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$SYSTEMCTL_LOG"
exit 0
STUB
chmod +x "$TEST_ROOT/bin/systemctl"
export PATH="$TEST_ROOT/bin:$PATH"

source "$REPO_ROOT/scripts/portfolio.sh"

fail(){ printf 'FAIL: %s\n' "$*" >&2; exit 1; }
pass(){ printf 'PASS: %s\n' "$*"; }

command -v sqlite3 >/dev/null 2>&1 || fail "sqlite3 CLI is required"
sqlite3 "$DB_FILE" "CREATE TABLE marker(value TEXT); INSERT INTO marker VALUES('before');"
printf 'initial config\n' > "$ENV_FILE"
chmod 0640 "$ENV_FILE"
printf 'original media\n' > "$STORAGE_DIR/keep.txt"

backup="$(create_backup)" || fail "backup creation failed"
[ -s "$backup" ] || fail "backup archive is missing"
[ -s "$backup.sha256" ] || fail "backup checksum is missing"
[ "$(stat -c '%a' "$backup")" = "600" ] || fail "backup permissions are not 0600"
pass "backup archive, checksum and restrictive permissions"

# A checksum mismatch must fail before the service is stopped.
bad_checksum="$TEST_ROOT/bad-checksum.tar.gz"
cp "$backup" "$bad_checksum"
sha256sum "$bad_checksum" > "$bad_checksum.sha256"
printf 'tamper' >> "$bad_checksum"
if (restore_backup "$bad_checksum") >/dev/null 2>&1; then fail "tampered backup was accepted"; fi
if grep -q '^stop ' "$SYSTEMCTL_LOG" 2>/dev/null; then fail "service was stopped before checksum validation"; fi
pass "checksum mismatch is rejected before service interruption"

# A path-traversal archive must be rejected before extraction or service stop.
bad_path="$TEST_ROOT/bad-path.tar.gz"
python3 - "$bad_path" <<'PY'
import io, sys, tarfile
with tarfile.open(sys.argv[1], "w:gz") as archive:
    member = tarfile.TarInfo("payload/../../outside.txt")
    member.size = 1
    archive.addfile(member, io.BytesIO(b"x"))
PY
sha256sum "$bad_path" > "$bad_path.sha256"
if (restore_backup "$bad_path") >/dev/null 2>&1; then fail "path-traversal archive was accepted"; fi
if grep -q '^stop ' "$SYSTEMCTL_LOG" 2>/dev/null; then fail "service was stopped before archive path validation"; fi
pass "archive path traversal is rejected before service interruption"

# Restore must replace storage exactly and restore the database/configuration.
sqlite3 "$DB_FILE" "INSERT INTO marker VALUES('after-backup');"
printf 'extra media\n' > "$STORAGE_DIR/extra.txt"
wait_for_health(){ return 0; }
restore_backup "$backup" || fail "valid restore failed"
[ "$(sqlite3 "$DB_FILE" "SELECT value FROM marker;")" = "before" ] || fail "database was not restored"
[ -f "$STORAGE_DIR/keep.txt" ] || fail "original media is missing"
[ ! -e "$STORAGE_DIR/extra.txt" ] || fail "restore merged storage instead of replacing it"
[ "$(cat "$ENV_FILE")" = "initial config" ] || fail "configuration was not restored"
pass "valid restore restores DB/config and replaces media exactly"

# If readiness fails, the pre-restore database and media must be put back.
sqlite3 "$DB_FILE" "INSERT INTO marker VALUES('rollback-state');"
printf 'rollback media\n' > "$STORAGE_DIR/rollback.txt"
wait_for_health(){ return 1; }
if restore_backup "$backup" >/dev/null 2>&1; then fail "restore should fail when readiness fails"; fi
[ "$(sqlite3 "$DB_FILE" "SELECT COUNT(*) FROM marker WHERE value='rollback-state';")" = "1" ] || fail "database rollback failed"
[ -f "$STORAGE_DIR/rollback.txt" ] || fail "storage rollback failed"
pass "failed readiness triggers rollback to the pre-restore state"

# Ordinary uninstall must preserve data and configuration.
mkdir -p "$APP_ROOT" "$DATA_ROOT" "$CONF_DIR" "$(dirname "$SERVICE_UNIT")"
touch "$APP_ROOT/app-file" "$DATA_ROOT/user-data" "$CONF_DIR/portfolio.env" "$SERVICE_UNIT"
EXTRA_ARGS=(--yes)
UNATTENDED=0
cmd_uninstall >/dev/null
[ ! -e "$APP_ROOT" ] || fail "ordinary uninstall retained application files"
[ -f "$DATA_ROOT/user-data" ] || fail "ordinary uninstall removed user data"
[ -f "$CONF_DIR/portfolio.env" ] || fail "ordinary uninstall removed configuration"
pass "ordinary uninstall preserves data and configuration"

# Purge is explicitly destructive and removes the retained data/configuration.
mkdir -p "$APP_ROOT" "$DATA_ROOT" "$CONF_DIR"
touch "$APP_ROOT/app-file" "$DATA_ROOT/user-data" "$CONF_DIR/portfolio.env"
EXTRA_ARGS=(--yes --purge)
cmd_uninstall >/dev/null
[ ! -e "$APP_ROOT" ] && [ ! -e "$DATA_ROOT" ] && [ ! -e "$CONF_DIR" ] || fail "confirmed purge did not remove all deployment data"
pass "confirmed purge removes application, data and configuration"

# Both site variants trust the Cloudflare visitor header from Cloudflare ranges only.
DOMAIN=example.test PORT=3000
for mode in http tls; do
  (write_nginx_site "$mode" >/dev/null 2>&1) || true
  [ "$(grep -c 'real_ip_header CF-Connecting-IP;' "$NGINX_AVAILABLE")" -eq 1 ] || fail "$mode site lost the Cloudflare visitor header"
  grep -q 'set_real_ip_from 173.245.48.0/20;' "$NGINX_AVAILABLE" || fail "$mode site lost the Cloudflare ranges"
  ! grep -q '__REALIP__' "$NGINX_AVAILABLE" || fail "$mode site kept a placeholder"
done
pass "nginx site restores the visitor address behind Cloudflare"
