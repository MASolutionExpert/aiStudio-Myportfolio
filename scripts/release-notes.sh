#!/usr/bin/env bash
# Generate the GitHub Release body (markdown) for a tag.
#
# Lives in the repo instead of inline YAML because a YAML block scalar cannot contain an
# unindented heredoc terminator, and because these commands must pass scripts/check-readme.sh
#   verify:  bash scripts/release-notes.sh v0.5.0 ghcr.io/owner/repo:v0.5.0 owner/repo <sha>
set -uo pipefail

TAG="${1:?usage: release-notes.sh <tag>  <repo> [sha]}"
IMAGE="${2:-}"
REPO="${3:-MASolutionExpert/aiStudio-Myportfolio}"
SHA="${4:-$(git rev-parse HEAD 2>/dev/null || echo unknown)}"

VERSION="${TAG#v}"
SLUG="$(printf '%s' "$REPO" | tr '[:upper:]' '[:lower:]')"
IMAGE="${IMAGE:-ghcr.io/${SLUG}:${TAG}}"

cat <<MD
## ${TAG}

Commit \`${SHA:0:7}\` · image \`ghcr.io/${SLUG}:latest\` (also \`${TAG}\`)

## Install on a fresh Ubuntu 22.04 / 24.04 server

Repository and GHCR packages are **public** — no token required.

\`\`\`bash
git clone https://github.com/MASolutionExpert/aiStudio-Myportfolio.git
cd aiStudio-Myportfolio
sudo bash scripts/install.sh install --domain example.com --email admin@example.com --port 3000
\`\`\`

Flags: `--domain` (public hostname, default `localhost`), `--email` (Let's Encrypt contact), `--no-tls` (plain HTTP nginx, no certbot), `--port` (host port, default `3000`), `--build` (build images locally instead of pulling from GHCR), `--yes` (non-interactive).

Everything needed ships inside the clone: `docker-compose.yml`, `.env.example`, `deploy/nginx/portfolio.conf.template`, `scripts/docker-entrypoint.sh`.

## Everyday commands

\`\`\`bash
sudo bash scripts/install.sh status      # containers and exposed ports
sudo bash scripts/install.sh logs        # recent container logs
sudo bash scripts/install.sh doctor      # environment prerequisites
sudo bash scripts/install.sh update      # pull new images and restart
sudo bash scripts/install.sh selftest    # installer self-checks
sudo bash scripts/install.sh uninstall   # remove stack, data and nginx site
\`\`\`

## Changelog
MD

if [ -f "$(dirname "$0")/../CHANGELOG.md" ]; then
  awk -v ver="$VERSION" '
    started && /^```/ { exit }
    started && /^## \[/ && $0 !~ "\\[" ver "\\]" { exit }
    started { print }
    $0 ~ "^## \\[" ver "\\]" { started = 1 }
  ' "$(dirname "$0")/../CHANGELOG.md"
fi
