# Deploying to a Debian VPS

Setup: Puma (Rails) as a systemd service on localhost, your existing nginx in front (HTTPS from certbot), PostgreSQL on the same server,
code copied from your computer with rsync. Documents stay in Google Drive, so the database is the only data on the server.

Replace `portfolio.example.com` with your host name and `YOUR_SERVER_IP` with the server address everywhere.

## 0. Before you start

- Point a DNS **A record** of your host name to the server IP (HTTPS certificates need it).
- nginx and certbot are already installed for your other sites (if certbot is missing: `apt install certbot python3-certbot-nginx`).
- Ruby: the app needs Ruby 3.2 or newer (`.ruby-version` says 3.2.2). On the server run `ruby -v`.
  Debian's own Ruby is often older; if so install 3.2.2 for the `deploy` user with rbenv or mise
  and keep `.ruby-version` equal to the installed version.
- Make sure `bin/rails test` passes and `db/schema.rb` is up to date (it changes when you run `bin/rails db:migrate` locally).

## 1. Server basics (as root or with sudo)

```bash
apt update && apt install -y build-essential libpq-dev libyaml-dev libssl-dev zlib1g-dev libffi-dev \
  git rsync curl ufw fail2ban unattended-upgrades

adduser --disabled-password --gecos "" deploy
mkdir -p /home/deploy/.ssh && cp ~/.ssh/authorized_keys /home/deploy/.ssh/ && chown -R deploy:deploy /home/deploy/.ssh

mkdir -p /opt/estate-portfolio && chown deploy:deploy /opt/estate-portfolio
install -d -o deploy -g deploy /var/backups/estate-portfolio

# skip this line if the server already has a firewall (a wrong rule can lock you out of SSH)
ufw allow OpenSSH && ufw allow 80 && ufw allow 443 && ufw --force enable

# lets the deploy user restart only this service
echo 'deploy ALL=(root) NOPASSWD: /usr/bin/systemctl restart estate-portfolio' > /etc/sudoers.d/estate-portfolio
chmod 440 /etc/sudoers.d/estate-portfolio
```

## 2. Database

```bash
DBPASS=$(openssl rand -hex 24); echo "$DBPASS"   # note it: it goes into the env file as APP_DATABASE_PASSWORD
sudo -u postgres psql -c "CREATE ROLE estate_portfolio LOGIN PASSWORD '$DBPASS';"
sudo -u postgres createdb -O estate_portfolio estate_portfolio
PGPASSWORD="$DBPASS" psql -h 127.0.0.1 -U estate_portfolio estate_portfolio -c "select 1"   # must work
```

## 3. Secrets file

```bash
cp deploy/production.env.example /etc/estate-portfolio.env     # copy it to the server first (scp)
chown root:deploy /etc/estate-portfolio.env && chmod 640 /etc/estate-portfolio.env
nano /etc/estate-portfolio.env
```

Fill in `APP_HOST`, `SECRET_KEY_BASE` (`openssl rand -hex 64`), `APP_DATABASE_PASSWORD`, `ADMIN_EMAIL`, `ADMIN_PASSWORD`
and the four Google Drive values (README, section Google Drive). Keep values free of quotes, spaces, `$` and `#`.

## 4. Service and web server

```bash
cp deploy/estate-portfolio.service /etc/systemd/system/
systemctl daemon-reload && systemctl enable estate-portfolio

cp deploy/nginx.conf /etc/nginx/sites-available/estate-portfolio     # edit the host name first
ln -s /etc/nginx/sites-available/estate-portfolio /etc/nginx/sites-enabled/
nginx -t && systemctl reload nginx
certbot --nginx -d portfolio.example.com                             # adds HTTPS and the redirect
```

Your other two sites are not touched; this only adds a third server block. Keep the `Host` and `X-Forwarded-Proto` lines in it:
the app uses them to know it is served over HTTPS.

## 5. First release (from your computer)

```bash
deploy/push.sh deploy@YOUR_SERVER_IP
```

This copies the code, installs gems, backs up and migrates the database, builds the assets and restarts the app.
Then create the first admin user (once; the seed is safe to repeat):

```bash
ssh deploy@YOUR_SERVER_IP "bash -lc 'cd /opt/estate-portfolio && set -a && . /etc/estate-portfolio.env && set +a && bin/rails db:seed'"
```

Now remove `ADMIN_PASSWORD` from `/etc/estate-portfolio.env`, open `https://portfolio.example.com`, log in and change nothing else
until the checks below pass.

## 6. Check it works

- `https://portfolio.example.com/up` shows a green page; the login page opens over HTTPS (padlock).
- Log in, open Properties and Finance. Upload a document to see that Google Drive works.
- Admin menu, AI agents: create a token and connect your assistant to `https://portfolio.example.com/mcp` (README, section AI agent interface).
- Logs: `journalctl -u estate-portfolio -f` (app), `/var/log/nginx/error.log` (web server).

## 7. Backups

`deploy/release.sh` dumps the database before every migration. Add a nightly dump as the deploy user (`crontab -e`):

```
15 3 * * * /opt/estate-portfolio/deploy/backup.sh
```

Dumps stay 30 days in `/var/backups/estate-portfolio/`. **Copy them off the server** too (a second machine, or rclone to another
storage), because a dump on the same disk does not survive losing the server. Test a restore once:
`gunzip -c db-YYYY-MM-DD.sql.gz | psql -h 127.0.0.1 -U estate_portfolio estate_portfolio_restore_test`.

## 8. Updating, and when something goes wrong

- Update: `deploy/push.sh deploy@YOUR_SERVER_IP` (the app restarts in a couple of seconds).
- Release fails at a step: it stops there and the old process keeps running until the restart step, so fix and run it again.
- Bad release: deploy the previous code again; if a migration changed data, restore the pre-release dump from `/var/backups/estate-portfolio/`.
- Rails console: `ssh deploy@YOUR_SERVER_IP "bash -lc 'cd /opt/estate-portfolio && set -a && . /etc/estate-portfolio.env && set +a && bin/rails console'"`.
- Test without HTTPS on the server itself: set `FORCE_SSL=false` in the env file and restart; remove it afterwards.

## Notes

- Time zone is Europe/Prague in the app; the server clock can stay UTC.
- Only nginx (80/443) and SSH are reachable from outside; Puma listens on `127.0.0.1:3000` only; PostgreSQL is not exposed.
- `deploy/Caddyfile` is an unused alternative (Caddy instead of nginx), as are the Kamal/Docker files from the Rails skeleton.
