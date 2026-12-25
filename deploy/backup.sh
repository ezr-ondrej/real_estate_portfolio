#!/usr/bin/env bash
# Nightly PostgreSQL dump, kept 30 days. Run by cron as the deploy user (see DEPLOY.md).
# Documents live in Google Drive; the database is the only data stored on this server.
set -euo pipefail
. /etc/estate-portfolio.env
DIR=/var/backups/estate-portfolio
mkdir -p "$DIR"
PGPASSWORD="$APP_DATABASE_PASSWORD" pg_dump -h 127.0.0.1 -U estate_portfolio estate_portfolio | gzip > "$DIR/db-$(date +%F).sql.gz"
find "$DIR" -name 'db-*.sql.gz' -mtime +30 -delete
