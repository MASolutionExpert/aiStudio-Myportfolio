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

Paste this **single line** as root. It asks for your GitHub token with hidden input (the
token never appears in the command, in shell history values, or in any log), downloads the
release, and opens the deploy console.

\`\`\`bash
sudo install -d -m 700 /opt/portfolio && read -r -s -p "GitHub token (Contents:Read + Packages:Read): " GH_TOKEN && echo && curl -fsSL -H "Authorization: Bearer \$GH_TOKEN" https://api.github.com/repos/${REPO}/tarball/refs/heads/main | sudo tar -xz --strip-components=1 -C /opt/portfolio && sudo GH_TOKEN="\$GH_TOKEN" bash /opt/portfolio/scripts/install.sh; unset GH_TOKEN
\`\`\`

Choose **1** (Install). The console then does, in order: host packages, Docker + Compose,
source, secrets, your domain and TLS, the first admin account, the container image (pulled
from ghcr.io, built locally only if that is impossible), Nginx, the firewall, migrations and
the health check.

## Quick one-liner (curl | bash)

\`\`\`bash
curl -fsSL https://raw.githubusercontent.com/${REPO}/main/scripts/install.sh | sudo bash
\`\`\`

## Everyday commands

\`\`\`bash
sudo portfolio-deploy                  # the menu again
sudo portfolio-deploy update           # backup, git pull, pull :latest, migrate, restart
sudo portfolio-deploy doctor           # read-only diagnostics report
sudo portfolio-deploy status           # containers, endpoints, versions
sudo portfolio-deploy logs             # application / nginx / installer
sudo portfolio-deploy token            # inspect, replace or remove the stored token
sudo portfolio-deploy uninstall        # remove everything
\`\`\`

## Where the token lives

\`/etc/portfolio/credentials\`, owned by \`root\`, mode \`0600\`, outside the repository so a git
operation can never copy it into an image or a working tree. It is verified twice before being
saved (repository read access and a ghcr.io pull credential) and it is never echoed, logged, or
placed in a git remote URL. \`portfolio-deploy token\` lets you replace or shred it.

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
