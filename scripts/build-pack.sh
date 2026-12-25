#!/usr/bin/env bash
# build-pack.sh - build the Docker-free "runtime pack" of the portfolio app.
#
# Usage:
#   bash scripts/build-pack.sh --version <tag> --arch linux-x64|linux-arm64 --out <dir>
#
# The pack is the only artifact a server downloads. It contains everything the
# server needs to run the app without Node, npm, a compiler or Docker:
#
#   portfolio/
#     VERSION              the release tag
#     ARCH                 linux-x64 | linux-arm64
#     node/                Node.js 24 LTS runtime (bin/node, lib/, ...)
#     app/                 application tree + .next build + production node_modules
#     bin/portfolio-start.sh  migrate -> (optional seed) -> exec next start
#
# The script is safe to run twice in a row (a fresh staging directory is
# created every time) and needs nothing but bash, node/npm, curl and tar.
#
# Cross-architecture note:
#   The JavaScript runtime (node/) is architecture independent - it is simply
#   downloaded for the requested target. The native modules are NOT: the
#   Prisma schema engine, better-sqlite3 and @node-rs/argon2 are compiled for the machine that
#   runs npm ci. Therefore a linux-arm64 pack MUST be built on an arm64
#   machine (the CI matrix does exactly that); building it on x64 produces a
#   pack whose native modules cannot load on the target.
set -euo pipefail

# ---------------------------------------------------------------------------
# Defaults / constants
# ---------------------------------------------------------------------------
# Pinned Node.js 24 LTS ("Krypton"). The variable is deliberately NOT called
# NODE_VERSION: that name is already used by several CI images and would
# silently override the pin.
NODE_VERSION="${PACK_NODE_VERSION:-v24.24.0}"
NODE_VERSION="v${NODE_VERSION#v}"        # always v<major>.<minor>.<patch>
NODE_DIST="https://nodejs.org/dist"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

VERSION=""
ARCH=""
OUT_DIR=""

# Application tree that has to end up inside the pack.
APP_PATHS=(
  "app"
  "src"
  "prisma"
  "prisma.config.ts"
  "public"
  "scripts/seed.ts"
  "scripts/portfolio.sh"
  "package.json"
  "package-lock.json"
  "next.config.mjs"
  "tsconfig.json"
  "eslint.config.mjs"
  "postcss.config.mjs"
  "next-env.d.ts"
  "instrumentation.ts"
)

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
log()  { printf '==> %s\n' "$*"; }
info() { printf '    %s\n' "$*"; }
die()  { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'USAGE'
Usage: bash scripts/build-pack.sh --version <tag> --arch linux-x64|linux-arm64 --out <dir>

  --version <tag>   release tag written to portfolio/VERSION (e.g. v0.5.3-rc.37)
  --arch <arch>     target architecture: linux-x64 or linux-arm64
  --out <dir>       output directory for the tarball and its .sha256 manifest
  --help            show this help

Environment:
  PACK_NODE_VERSION   Node.js version to bundle (default: v24.24.0)
USAGE
}

need_value() {
  [ "$2" -ge 2 ] || die "option $1 requires a value"
}

host_arch() {
  case "$(uname -m)" in
    x86_64|amd64)  echo "linux-x64" ;;
    aarch64|arm64) echo "linux-arm64" ;;
    *)             echo "unknown" ;;
  esac
}

# ---------------------------------------------------------------------------
# Arguments
# ---------------------------------------------------------------------------
while [ "$#" -gt 0 ]; do
  case "$1" in
    --version) need_value "$1" "$#"; VERSION="$2"; shift 2 ;;
    --version=*) VERSION="${1#*=}"; shift ;;
    --arch) need_value "$1" "$#"; ARCH="$2"; shift 2 ;;
    --arch=*) ARCH="${1#*=}"; shift ;;
    --out) need_value "$1" "$#"; OUT_DIR="$2"; shift 2 ;;
    --out=*) OUT_DIR="${1#*=}"; shift ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'ERROR: unknown argument: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done

[ -n "$VERSION" ] || { printf 'ERROR: --version is required\n' >&2; usage >&2; exit 2; }
[ -n "$ARCH" ]    || { printf 'ERROR: --arch is required\n' >&2; usage >&2; exit 2; }
[ -n "$OUT_DIR" ] || { printf 'ERROR: --out is required\n' >&2; usage >&2; exit 2; }

case "$VERSION" in
  v[0-9]*.[0-9]*.[0-9]*) : ;;
  *) die "invalid --version '$VERSION' (expected e.g. v0.5.3-rc.37)" ;;
esac

case "$ARCH" in
  linux-x64|linux-arm64) : ;;
  *) die "invalid --arch '$ARCH' (expected linux-x64 or linux-arm64)" ;;
esac

command -v node >/dev/null 2>&1 || die "node is required to build the pack"
command -v npm  >/dev/null 2>&1 || die "npm is required to build the pack"
command -v curl >/dev/null 2>&1 || die "curl is required to download the Node.js runtime"
command -v tar  >/dev/null 2>&1 || die "tar is required to build the pack"

mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"

# ---------------------------------------------------------------------------
# Staging directory (fresh on every run)
# ---------------------------------------------------------------------------
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/portfolio-pack.XXXXXX")"
cleanup() { rm -rf "$STAGE"; }
trap cleanup EXIT

PACK_DIR="$STAGE/portfolio"
APP_DIR="$PACK_DIR/app"
mkdir -p "$PACK_DIR/node" "$PACK_DIR/bin" "$APP_DIR"

log "Building runtime pack $VERSION for $ARCH"
info "staging directory: $STAGE"
info "output directory:   $OUT_DIR"

HOST_ARCH="$(host_arch)"
if [ "$HOST_ARCH" != "$ARCH" ]; then
  log "WARNING: building $ARCH on a $HOST_ARCH host"
  info "the bundled Node.js runtime targets $ARCH, but the native modules"
  info "(Prisma engines, @node-rs/argon2) are compiled for $HOST_ARCH."
  info "a $ARCH pack MUST be built on a $ARCH machine - CI builds it there."
fi

# better-sqlite3 is compiled against one Node major, so the build host must use
# the same major that the pack ships.
BUILD_NODE="$(node --version)"
[ "${BUILD_NODE%%.*}" = "${NODE_VERSION%%.*}" ] \
  || die "build with Node ${NODE_VERSION%%.*} (this host runs $BUILD_NODE)"

# ---------------------------------------------------------------------------
# 1. Copy the application tree
# ---------------------------------------------------------------------------
copy_tracked_files() {
  # git ls-files gives exactly the tracked sources. It is used even when the
  # working tree is dirty: the index decides what is shipped, not the mtimes.
  local -a tracked=()
  mapfile -d '' -t tracked < <(git -C "$REPO_ROOT" ls-files -z -- "${APP_PATHS[@]}" 2>/dev/null || true)
  [ "${#tracked[@]}" -gt 0 ] || return 1
  local f
  for f in "${tracked[@]}"; do
    [ -f "$REPO_ROOT/$f" ] || continue
    mkdir -p "$APP_DIR/$(dirname "$f")"
    cp -p "$REPO_ROOT/$f" "$APP_DIR/$f"
  done
  return 0
}

copy_fallback() {
  # No usable git index: copy the same paths while excluding build artifacts,
  # dependencies and local state.
  local -a items=()
  local p
  for p in "${APP_PATHS[@]}"; do
    [ -e "$REPO_ROOT/$p" ] && items+=("$p")
  done
  [ "${#items[@]}" -gt 0 ] || return 1
  tar -cf - \
    --exclude='node_modules' \
    --exclude='.next' \
    --exclude='.git' \
    --exclude='.env' \
    --exclude='.env.*' \
    --exclude='*.sqlite' \
    --exclude='*.sqlite-wal' \
    --exclude='*.sqlite-shm' \
    --exclude='*.tsbuildinfo' \
    -C "$REPO_ROOT" "${items[@]}" | tar -xf - -C "$APP_DIR"
}

log "Copying the application tree into the pack"
if command -v git >/dev/null 2>&1 && git -C "$REPO_ROOT" rev-parse --git-dir >/dev/null 2>&1; then
  if copy_tracked_files; then
    info "source: git ls-files (tracked files only)"
  else
    copy_fallback || die "could not copy the application tree"
    info "source: fallback copy (git index unavailable)"
  fi
else
  copy_fallback || die "could not copy the application tree"
  info "source: fallback copy (git not available)"
fi

for required in package.json package-lock.json next.config.mjs prisma/schema.prisma prisma.config.ts app src scripts/seed.ts; do
  [ -e "$APP_DIR/$required" ] || die "the application tree is incomplete: $required is missing"
done

# ---------------------------------------------------------------------------
# 2. Production dependencies, Prisma client and the production build
# ---------------------------------------------------------------------------
cd "$APP_DIR"

log "Installing production dependencies (npm ci --omit=dev)"
npm ci --omit=dev --no-audit --no-fund

log "Generating the Prisma client"
npx prisma generate

# next build type-checks and lints the project, so the dev toolchain
# (typescript, eslint) has to be present while building. It is removed again
# right after the build: the pack ships production dependencies only.
log "Installing the build toolchain (dev dependencies, removed again below)"
# The e2e browser binaries are not needed to build the pack.
PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1 npm ci --no-audit --no-fund

log "Building the production bundle (no live database)"
# Production config validation requires an explicit secret during compilation.
# This value is build-only and must never be embedded in the shipped bundle.
BUILD_SESSION_SECRET="ci-build-only-session-secret-32-characters"
NODE_ENV=production DATABASE_URL="file:/tmp/portfolio-build-placeholder.sqlite" \
  SESSION_SECRET="$BUILD_SESSION_SECRET" npm run build

[ -d "$APP_DIR/.next" ] || die "the production build did not produce app/.next"
if grep -R -F -- "$BUILD_SESSION_SECRET" "$APP_DIR/.next/server" "$APP_DIR/.next/static" >/dev/null 2>&1; then
  die "the build-only session secret was embedded in the production bundle"
fi

log "Reducing node_modules to production dependencies only"
npm ci --omit=dev --no-audit --no-fund

# The pack is downloaded by small servers, so everything that only exists for
# the build is removed again. All of this was verified by unpacking the pack,
# running bin/portfolio-start.sh and probing /api/healthz and /api/readyz.
log "Removing the build-only artifacts from the pack"
# The webpack cache is a build artefact (hundreds of megabytes).
rm -rf "$APP_DIR/.next/cache"
rm -rf "$APP_DIR/node_modules/.cache"
# The SWC binary compiles the sources; at runtime next start only loads the
# compiled output, so no compiler is shipped to the server.
rm -rf "$APP_DIR"/node_modules/@next/swc-*
# sharp ships a musl build that a glibc server never loads.
rm -rf "$APP_DIR"/node_modules/@img/sharp-libvips-linuxmusl-*

# Optional peers of next and prisma that npm installs although nothing runs them.
rm -rf "$APP_DIR"/node_modules/playwright "$APP_DIR"/node_modules/playwright-core \
  "$APP_DIR"/node_modules/@playwright "$APP_DIR"/node_modules/typescript

log "Regenerating the Prisma client for the production tree"
npx prisma generate

# Source maps, type declarations, the Studio web UI, an embedded Postgres and
# the query compilers for other databases are never loaded by this app.
find "$APP_DIR/node_modules" -type f \
  \( -name '*.map' -o -name '*.d.ts' -o -name '*.d.mts' -o -name '*.d.cts' \) -delete
find "$APP_DIR/node_modules/@prisma/client/runtime" "$APP_DIR/node_modules/prisma/build" \
  -type f -name 'query_compiler_*' ! -name '*sqlite*' -delete
rm -rf "$APP_DIR"/node_modules/@prisma/studio-core/dist/ui "$APP_DIR"/node_modules/@electric-sql \
  "$APP_DIR"/node_modules/elkjs "$APP_DIR"/node_modules/@visx "$APP_DIR"/node_modules/next/dist/docs \
  "$APP_DIR"/node_modules/better-sqlite3/{deps,src}

[ -x "$APP_DIR/node_modules/.bin/next" ]   || die "node_modules/.bin/next is missing"
[ -x "$APP_DIR/node_modules/.bin/prisma" ] || die "node_modules/.bin/prisma is missing"
[ -x "$APP_DIR/node_modules/.bin/tsx" ]    || die "node_modules/.bin/tsx is missing"

# ---------------------------------------------------------------------------
# 3. The bundled Node.js runtime
# ---------------------------------------------------------------------------
NODE_TARBALL="node-${NODE_VERSION}-${ARCH}.tar.gz"
NODE_URL="${NODE_DIST}/${NODE_VERSION}/${NODE_TARBALL}"

log "Downloading the Node.js runtime: $NODE_URL"
curl -fsSL --retry 3 --retry-delay 2 -o "$STAGE/$NODE_TARBALL" "$NODE_URL"
curl -fsSL --retry 3 --retry-delay 2 -o "$STAGE/SHASUMS256.txt" "${NODE_DIST}/${NODE_VERSION}/SHASUMS256.txt"

( cd "$STAGE" && grep -F " $NODE_TARBALL" SHASUMS256.txt | sha256sum -c - ) \
  || die "the checksum of $NODE_TARBALL does not match SHASUMS256.txt"

tar -xzf "$STAGE/$NODE_TARBALL" --strip-components=1 -C "$PACK_DIR/node"
[ -x "$PACK_DIR/node/bin/node" ] || die "the bundled Node.js runtime is incomplete"
info "$("$PACK_DIR/node/bin/node" --version)"
# The server only runs node itself: headers, npm and docs are not shipped.
rm -rf "$PACK_DIR"/node/include "$PACK_DIR"/node/share "$PACK_DIR"/node/lib/node_modules \
  "$PACK_DIR"/node/bin/{npm,npx,corepack} "$PACK_DIR"/node/{CHANGELOG,README}.md
# Drop command links that pointed into removed packages.
find "$APP_DIR/node_modules/.bin" -xtype l -delete

# ---------------------------------------------------------------------------
# 4. The start script
# ---------------------------------------------------------------------------
log "Writing bin/portfolio-start.sh"
cat > "$PACK_DIR/bin/portfolio-start.sh" <<'START_SCRIPT'
#!/usr/bin/env bash
# portfolio-start.sh - start the portfolio server from an unpacked runtime pack.
#
#   migrate -> (optional idempotent seed) -> exec next start
#
# Everything it needs is inside the pack: the Node.js runtime lives in
# ../node and the production dependencies in ../app/node_modules.
set -euo pipefail

PACK_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_DIR="$PACK_ROOT/app"

export PATH="$PACK_ROOT/node/bin:$PATH"
export NODE_ENV="${NODE_ENV:-production}"

command -v node >/dev/null 2>&1 || {
  echo "portfolio-start: the bundled Node.js runtime is missing ($PACK_ROOT/node/bin/node)" >&2
  exit 1
}

[ -n "${DATABASE_URL:-}" ] || {
  echo "portfolio-start: DATABASE_URL is required (see /etc/portfolio/portfolio.env)" >&2
  exit 1
}
export DATABASE_URL

cd "$APP_DIR"

echo "[portfolio] applying database migrations..."
./node_modules/.bin/prisma migrate deploy

if [ "${AUTO_SEED:-false}" = "true" ]; then
  echo "[portfolio] seeding (idempotent)..."
  ./node_modules/.bin/tsx scripts/seed.ts
fi

PORT="${PORT:-3000}"
HOST="${HOST:-127.0.0.1}"

echo "[portfolio] starting the server on $HOST:$PORT ..."
exec ./node_modules/.bin/next start -p "$PORT" -H "$HOST"
START_SCRIPT
chmod 0755 "$PACK_DIR/bin/portfolio-start.sh"
bash -n "$PACK_DIR/bin/portfolio-start.sh" || die "the generated start script is not valid bash"

# ---------------------------------------------------------------------------
# 5. Pack metadata
# ---------------------------------------------------------------------------
printf '%s\n' "$VERSION" > "$PACK_DIR/VERSION"
printf '%s\n' "$ARCH" > "$PACK_DIR/ARCH"

# ---------------------------------------------------------------------------
# 6. Tarball and manifest
# ---------------------------------------------------------------------------
TARBALL="portfolio-server-${VERSION}-${ARCH}.tar.gz"
rm -f "$OUT_DIR/$TARBALL" "$OUT_DIR/$TARBALL.sha256"

log "Creating $TARBALL"
tar -czf "$OUT_DIR/$TARBALL" -C "$STAGE" portfolio

( cd "$OUT_DIR" && sha256sum "$TARBALL" > "$TARBALL.sha256" ) || die "could not create the SHA-256 manifest"

SHA256="$(cut -d' ' -f1 < "$OUT_DIR/$TARBALL.sha256")"
SIZE_HUMAN="$(du -h "$OUT_DIR/$TARBALL" | cut -f1)"

log "Pack ready"
info "file:      $OUT_DIR/$TARBALL"
info "size:      $SIZE_HUMAN"
info "sha256:    $SHA256"
info "manifest:  $OUT_DIR/$TARBALL.sha256"
