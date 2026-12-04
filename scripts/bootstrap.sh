#!/usr/bin/env bash
set -Eeuo pipefail
if [ "$(id -u)" -eq 0 ]; then
  command -v curl >/dev/null 2>&1 || { apt-get update && apt-get install -y ca-certificates curl; }
else
  command -v curl >/dev/null 2>&1 || { echo "curl is required; run with sudo." >&2; exit 1; }
fi
curl --retry 3 --connect-timeout 10 -fsSL "https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/install.sh" | bash
