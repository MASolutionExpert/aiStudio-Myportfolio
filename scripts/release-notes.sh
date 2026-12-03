#!/usr/bin/env bash
# Generate the GitHub Release body (markdown) for a tag.
#
# Lives in the repo instead of inline YAML because a YAML block scalar cannot contain an
# unindented heredoc terminator, and because these commands must pass scripts/check-readme.sh
#   verify:  bash scripts/release-notes.sh v0.5.0 ghcr.io/owner/repo:v0.5.0 owner/repo <sha>
set -uo pipefail

TAG="${1:?usage: release-notes.sh <tag> <image> <repo> [sha]}"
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

### Quick one-liner (non-interactive)

\`\`\`bash
# public-repo-ok
curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/scripts/install.sh | sudo bash -s -- --one-liner
\`\`\`

Optional environment variables:

\`\`\`bash
# public-repo-ok
curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/scripts/install.sh | sudo DOMAIN=example.com SSL_EMAIL=admin@example.com ADMIN_PASSWORD=yourpassword bash -s -- --one-liner
\`\`\`

### Interactive install (recommended for first time)

\`\`\`bash
git clone https://github.com/MASolutionExpert/aiStudio-Myportfolio.git
cd aiStudio-Myportfolio
sudo bash scripts/install.sh install
\`\`\`

Pick **1** (Install). The console asks for domain, email, admin account, then does everything:
host packages, Docker + Compose, source, secrets, domain and TLS, admin account, container image (pulled from ghcr.io), Nginx, firewall, migrations and health check.

## Everyday commands

\`\`\`bash
sudo portfolio-deploy                  # the menu again
sudo portfolio-deploy update           # backup, git pull, pull :latest, migrate, restart
sudo portfolio-deploy doctor           # read-only diagnostics report
sudo portfolio-deploy status           # containers, endpoints, versions
sudo portfolio-deploy logs             # application / nginx / installer
sudo portfolio-deploy uninstall        # remove everything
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
