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
## Test candidate ${TAG}

Commit: \`${SHA}\`

Image: \`${IMAGE}\`

Quality gate: passed. This candidate is not Stable until explicitly approved.

## Install on Ubuntu 22.04 / 24.04

\`\`\`bash
# public-repo-ok: public repository bootstrap script
sudo apt-get update && sudo apt-get install -y ca-certificates curl && curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/scripts/bootstrap.sh -o /tmp/portfolio-bootstrap.sh && sudo bash /tmp/portfolio-bootstrap.sh
\`\`\`

The installer is interactive. It asks for the domain, HTTPS choice, certificate email when needed, application port and initial administrator credentials. No branch, release tag, Git operation or channel selection is required from the server operator.

## Server menu

Run \`sudo portfolio\` to open the TUI:
- Install or update to the latest tested candidate
- Downgrade to the latest owner-approved Stable release
- Status and health checks
- Live application logs
- Diagnostic report archive
- Backup, release list and deployment rollback

The server never updates automatically. It changes version only when Update or Downgrade is explicitly selected.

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
