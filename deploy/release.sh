#!/usr/bin/env bash
# Runs on the server as the deploy user (called by push.sh): install gems, migrate, build assets, restart.
set -euo pipefail
cd /opt/estate-portfolio
set -a; . /etc/estate-portfolio.env; set +a
export RAILS_ENV=production

bundle config set --local deployment true
bundle config set --local without "development test"
bundle install

echo "Backing up the database before migrating..."
deploy/backup.sh

bin/rails db:migrate
bin/rails assets:precompile

sudo systemctl restart estate-portfolio
sleep 3
curl -fsS -o /dev/null "http://127.0.0.1:${PORT:-3000}/up" -H "X-Forwarded-Proto: https" && echo "Release OK: app is up."
