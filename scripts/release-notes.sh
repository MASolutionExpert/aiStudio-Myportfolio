#!/usr/bin/env bash
# Generate the GitHub Release notes body for a tag.
#
# Kept in the repository (instead of inline YAML) because a YAML block scalar cannot hold an
# unindented heredoc terminator, and because docs commands need to be lint-checked by
# scripts/check-readme.sh the same way the README is.
#   verify with:  bash scripts/release-notes.sh v0.4.7 ghcr.io/owner/repo:v0.4.7 owner/repo <sha>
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

- Commit: \`${SHA}\`
- Image: \`ghcr.io/${SLUG}:latest\` (also \`${TAG}\`)

### Install on Ubuntu 22.04 / 24.04

**1. Add a read-only deploy key** (repository -> Settings -> Deploy keys -> Add deploy key) from:

\`\`\`bash
ssh-keygen -t ed25519 -C "portfolio-deploy" -f /root/.ssh/github_portfolio -N ""
cat /root/.ssh/github_portfolio.pub
\`\`\`

**2. Clone and install:**

\`\`\`bash
GIT_SSH_COMMAND="ssh -i /root/.ssh/github_portfolio -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new" git clone git@github.com:${REPO}.git /opt/portfolio && cd /opt/portfolio && bash scripts/ubuntu.sh install
\`\`\`

The wizard asks for the domain, the SSL choice and the first admin account; everything else
(Docker, Nginx, firewall, backups, image) is automatic.

### Upgrade later

\`\`\`bash
portfolio-deploy update      # pulls ghcr.io/${SLUG}:latest, or rebuilds locally
portfolio-deploy doctor      # read-only diagnostics
\`\`\`

### Changelog
MD

if [ -f "$(dirname "$0")/../CHANGELOG.md" ]; then
  awk -v ver="$VERSION" '
    started && /^```/ { exit }
    started && /^## \[/ && $0 !~ "\[" ver "\]" { exit }
    started { print }
    $0 ~ "^## \[" ver "\]" { started = 1 }
  ' "$(dirname "$0")/../CHANGELOG.md"
fi
