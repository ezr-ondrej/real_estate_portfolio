#!/usr/bin/env bash
# Run on your computer from the project root: deploy/push.sh deploy@portfolio.example.com
# Copies the code to the server and runs deploy/release.sh there.
set -euo pipefail
HOST="${1:?usage: deploy/push.sh user@host}"
cd "$(dirname "$0")/.."
rsync -az --delete --human-readable --exclude-from=deploy/rsync-exclude.txt ./ "$HOST:/opt/estate-portfolio/"
ssh "$HOST" "bash -lc /opt/estate-portfolio/deploy/release.sh"
