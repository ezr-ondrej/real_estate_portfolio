#!/usr/bin/env bash
# Runs on the server as the rails-app user (called by push.sh): fetch the code from GitHub, install gems,
# back up and migrate the database, build assets, restart.  Usage: release.sh [branch-or-tag]  (default: main)
set -euo pipefail
cd /srv/estate-portfolio
REF="${1:-main}"
set -a; . /etc/rails-apps/estate-portfolio.env; set +a
export RAILS_ENV=production
export PATH="$HOME/.local/bin:$HOME/.local/share/mise/shims:$PATH" # mise and its Ruby

git fetch --tags --prune origin
if git rev-parse -q --verify "refs/tags/$REF" >/dev/null; then
  git checkout -f --detach "refs/tags/$REF"
else
  git checkout -f -B "$REF" "origin/$REF"
fi
echo "Deploying $(git describe --tags --always) ($(git log -1 --format=%s))"

mise trust --quiet
mise install # installs the Ruby from mise.toml when it changed (the first time compiles it: several minutes)

bundle config set --local deployment true
bundle config set --local without "development test"
bundle install

echo "Backing up the database before migrating..."
deploy/backup.sh

bin/rails db:migrate
bin/rails assets:precompile

mise bootstrap linux systemd-units apply --yes # writes the unit from mise.toml, reloads systemd, restarts the app

systemctl --user restart dev.mise.estate-portfolio.service

# Health check through Puma's unix socket (same path as `bind` in config/puma.rb); waits up to 30 s for boot.
SOCKET="${PUMA_SOCKET:-/var/run/estate-portfolio/puma.sock}"
for _ in $(seq 1 30); do
  if curl -fsS -o /dev/null --unix-socket "$SOCKET" http://localhost/up -H "X-Forwarded-Proto: https"; then
    echo "Release OK: app is up."
    exit 0
  fi
  sleep 1
done
echo "Release FAILED: the app did not answer on $SOCKET. See DEPLOY.md, Troubleshooting." >&2
exit 1
