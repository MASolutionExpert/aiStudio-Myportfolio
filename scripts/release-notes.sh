#!/usr/bin/env bash
# Generate the GitHub Release notes body for a tag.
#
# Kept in the repository (instead of inline YAML) because a block scalar cannot contain an
# unindented heredoc terminator, and inline quoting here is what produced a broken
# `bash -n` script in CI before. Verify with:  bash scripts/release-notes.sh v0.4.7 ghcr.io/x/y:v0.4.7
set -euo pipefail

TAG="${1:?usage: release-notes.sh <tag> <image> [repo [sha]]}"
IMAGE="${2:-}"
REPO="${3:-MASolutionExpert/aiStudio-Myportfolio}"
SHA="${4:-$(git rev-parse HEAD 2>/dev/null || echo unknown)}"

VERSION="${TAG#v}"
SLUG="$(printf '%s' "$REPO" | tr '[:upper:]' '[:lower:]')"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

cat <<MD
## ${TAG}

- Commit: \`${SHA}\`
- Pullable image: \`ghcr.io/${SLUG}:latest\`
- Versioned image: \`${IMAGE:-ghcr.io/${SLUG}:${TAG}}\`

### Install / upgrade on Ubuntu

The repository is private, so \`raw.githubusercontent.com\` answers **404** unless a token is
sent. One token covers the download, the git clone and the \`ghcr.io\` image pull:

\`\`\`bash
read -rs "GH?GitHub token (Contents:read + Packages:read): " && echo
curl -fsSL -H "Authorization: Bearer \$GH" \\
  https://raw.githubusercontent.com/${REPO}/main/scripts/ubuntu.sh -o /tmp/pd.sh
sudo bash /tmp/pd.sh install --token "\$GH"; unset GH
\`\`\`

Already installed?

\`\`\`bash
sudo portfolio-deploy update      # pulls the newest :latest built from main
sudo portfolio-deploy doctor      # read-only report if anything fails
\`\`\`

### Changelog
MD

if [ -f "$ROOT/CHANGELOG.md" ]; then
  # Print the "## [X.Y.Z]" section body, stopping at the next section or code fence.
  awk -v ver="$VERSION" '
    started && /^```/ { exit }
    started && /^## \[/ && $0 !~ "\\[" ver "\\]" { exit }
    started { print }
    $0 ~ "^## \\[" ver "\\]" { started = 1 }
  ' "$ROOT/CHANGELOG.md"
fi
