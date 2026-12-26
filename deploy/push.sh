#!/usr/bin/env bash
# Run on your computer: deploy/push.sh rails-app@portfolio.example.com [branch-or-tag]
# Deploys what is on GitHub (not your working folder), so commit and push first.
set -euo pipefail
HOST="${1:?usage: deploy/push.sh user@host [branch-or-tag]}"
REF="${2:-main}"
cd "$(dirname "$0")/.."

if [ -n "$(git status --porcelain)" ]; then
  echo "Warning: you have uncommitted changes; they will NOT be deployed." >&2
fi
if git rev-parse -q --verify "refs/tags/$REF" >/dev/null || git rev-parse -q --verify "origin/$REF" >/dev/null; then
  git fetch -q origin
  if [ "$(git rev-parse "$REF")" != "$(git rev-parse "origin/$REF" 2>/dev/null || git rev-parse "$REF")" ]; then
    echo "Your local $REF differs from GitHub. Run 'git push' first." >&2
    exit 1
  fi
fi
ssh "$HOST" "bash -lc '/srv/estate-portfolio/deploy/release.sh $REF'"
