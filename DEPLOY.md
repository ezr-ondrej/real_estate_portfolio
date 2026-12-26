# Deploying to a Debian VPS

Setup: Puma (Rails) as a systemd service on localhost, your existing nginx in front (HTTPS from certbot), PostgreSQL on the same server,
code pulled from GitHub by the server (`git pull` via a read-only deploy key). Documents stay in Google Drive, so the database is the only data on the server.

Replace `portfolio.example.com` with your host name and `YOUR_SERVER_IP` with the server address everywhere.

## 0. Before you start

- Point a DNS **A record** of your host name to the server IP (HTTPS certificates need it).
- nginx and certbot are already installed for your other sites (if certbot is missing: `apt install certbot python3-certbot-nginx`).
- Ruby comes from mise: `mise.toml` and `.ruby-version` pin 3.4.13. Install mise for the `rails-app` user (step 1) and the
  release script installs the pinned Ruby for you.
- The code must be committed and pushed to GitHub (`git push`); the server deploys what is on GitHub, not your working folder.
- Make sure `bin/rails test` passes and `db/schema.rb` is up to date (it changes when you run `bin/rails db:migrate` locally).

## 1. Server basics (as root or with sudo)

```bash
apt update && apt install -y build-essential libpq-dev libyaml-dev libssl-dev zlib1g-dev libffi-dev \
  git curl ufw fail2ban unattended-upgrades

adduser --disabled-password --gecos "" rails-app
mkdir -p /home/rails-app/.ssh && cp ~/.ssh/authorized_keys /home/rails-app/.ssh/ && chown -R rails-app:rails-app /home/rails-app/.ssh

mkdir -p /srv/estate-portfolio && chown rails-app:rails-app /srv/estate-portfolio
install -d -o rails-app -g rails-app /var/backups/estate-portfolio

# skip this line if the server already has a firewall (a wrong rule can lock you out of SSH)
ufw allow OpenSSH && ufw allow 80 && ufw allow 443 && ufw --force enable

# the app runs as a systemd *user* service of rails-app: keep it running without a login, and across reboots
loginctl enable-linger rails-app
```

### mise (as the rails-app user)

```bash
sudo -u rails-app bash -c 'curl https://mise.run | sh'     # installs ~/.local/bin/mise
```

The service is declared in `mise.toml` (`[bootstrap.linux.systemd.units.estate-portfolio]`) as a systemd user unit
of the rails-app user, so no root access or sudo rule is needed to restart it. `release.sh` runs `mise trust`, `mise install`
(the first time this compiles Ruby: several minutes, needs the packages above) and
`mise bootstrap linux systemd-units apply --yes`, which writes the unit, enables it and restarts it.

### Deploy key and first clone (as the rails-app user)

GitHub accepts a given deploy key on **one repository only**, so the key your other apps use cannot be added to this repo.
Either create a new key for this app, or (usual setup) add a host alias per repo in `~rails-app/.ssh/config`:

```
Host github-estate
  HostName github.com
  User git
  IdentityFile ~/.ssh/estate_portfolio_deploy
  IdentitiesOnly yes
```

```bash
sudo -u rails-app ssh-keygen -t ed25519 -f /home/rails-app/.ssh/estate_portfolio_deploy -N "" -C "estate-portfolio deploy"
cat /home/rails-app/.ssh/estate_portfolio_deploy.pub     # GitHub repo > Settings > Deploy keys > Add (read-only)
sudo -u rails-app git clone git@github-estate:YOUR_USER/YOUR_REPO.git /srv/estate-portfolio
```

(`/srv/estate-portfolio` must be empty for the clone; the folder was created above.)

### Socket directory

`/var/run` is in memory and is emptied at every reboot, and `rails-app` cannot create folders there, so let systemd create it at boot.
Use the group nginx runs as (`www-data` on Debian) so nginx can reach the socket:

```bash
echo 'd /run/estate-portfolio 0750 rails-app www-data -' > /etc/tmpfiles.d/estate-portfolio.conf
systemd-tmpfiles --create /etc/tmpfiles.d/estate-portfolio.conf
```

In `config/puma.rb` the bind can carry the permissions: `bind "unix:///var/run/estate-portfolio/puma.sock?umask=0007"`
(owner and group may connect, nobody else).

## 2. Database

```bash
DBPASS=$(openssl rand -hex 24); echo "$DBPASS"   # note it: it goes into the env file as APP_DATABASE_PASSWORD
sudo -u postgres psql -c "CREATE ROLE estate_portfolio LOGIN PASSWORD '$DBPASS';"
sudo -u postgres createdb -O estate_portfolio estate_portfolio
PGPASSWORD="$DBPASS" psql -h 127.0.0.1 -U estate_portfolio estate_portfolio -c "select 1"   # must work
```

## 3. Secrets file

```bash
mkdir -p /etc/rails-apps && chown root:rails-app /etc/rails-apps && chmod 750 /etc/rails-apps   # skip if it exists from your other apps
cp deploy/production.env.example /etc/rails-apps/estate-portfolio.env     # copy it to the server first (scp)
chown root:rails-app /etc/rails-apps/estate-portfolio.env && chmod 640 /etc/rails-apps/estate-portfolio.env
nano /etc/rails-apps/estate-portfolio.env
```

Fill in `APP_HOST`, `SECRET_KEY_BASE` (`openssl rand -hex 64`), `APP_DATABASE_PASSWORD`, `ADMIN_EMAIL`, `ADMIN_PASSWORD`
and the four Google Drive values (README, section Google Drive). Keep values free of quotes, spaces, `$` and `#`.

## 4. Service and web server

```bash
# nothing to install for the app service: the first release creates it from mise.toml
cp deploy/nginx.conf /etc/nginx/sites-available/estate-portfolio     # edit the host name first
ln -s /etc/nginx/sites-available/estate-portfolio /etc/nginx/sites-enabled/
nginx -t && systemctl reload nginx
certbot --nginx -d portfolio.example.com                             # adds HTTPS and the redirect
```

Your other two sites are not touched; this only adds a third server block. Keep the `Host` and `X-Forwarded-Proto` lines in it:
the app uses them to know it is served over HTTPS.

## 5. First release

Commit and push your work, then from your computer:

```bash
git push
deploy/push.sh rails-app@YOUR_SERVER_IP            # deploys main; a tag or branch name can be added as 2nd argument
```

The server fetches the code, installs gems, backs up and migrates the database, builds the assets and restarts the app.
Then create the first admin user (once; the seed is safe to repeat):

```bash
ssh rails-app@YOUR_SERVER_IP "bash -lc 'export PATH=\$HOME/.local/share/mise/shims:\$PATH; cd /srv/estate-portfolio && set -a && . /etc/rails-apps/estate-portfolio.env && set +a && bin/rails db:seed'"
```

Now remove `ADMIN_PASSWORD` from `/etc/rails-apps/estate-portfolio.env`, open `https://portfolio.example.com`, log in and change nothing else
until the checks below pass.

## 6. Check it works

- `https://portfolio.example.com/up` shows a green page; the login page opens over HTTPS (padlock).
- Log in, open Properties and Finance. Upload a document to see that Google Drive works.
- Admin menu, AI agents: create a token and connect your assistant to `https://portfolio.example.com/mcp` (README, section AI agent interface).
- Logs: as the rails-app user (`sudo -iu rails-app`): `journalctl --user -u dev.mise.estate-portfolio.service -f` (app; if empty, see the troubleshooting note below), `/var/log/nginx/error.log` (web server).

## 7. Backups

`deploy/release.sh` dumps the database before every migration. Add a nightly dump as the rails-app user (`crontab -e`):

```
15 3 * * * /srv/estate-portfolio/deploy/backup.sh
```

Dumps stay 30 days in `/var/backups/estate-portfolio/`. **Copy them off the server** too (a second machine, or rclone to another
storage), because a dump on the same disk does not survive losing the server. Test a restore once:
`gunzip -c db-YYYY-MM-DD.sql.gz | psql -h 127.0.0.1 -U estate_portfolio estate_portfolio_restore_test`.

## 8. Updating, and when something goes wrong

- Update: `git push`, then `deploy/push.sh rails-app@YOUR_SERVER_IP` (the app restarts in a couple of seconds). `push.sh` refuses to run if your local branch differs from GitHub.
- Tag releases: `git tag release-2026-12-25 && git push --tags`.
- Release fails at a step: it stops there and the old process keeps running until the restart step, so fix and run it again.
- Bad release: `deploy/push.sh rails-app@YOUR_SERVER_IP release-2026-12-25` redeploys an earlier tag (or branch); if a migration changed data, restore the pre-release dump from `/var/backups/estate-portfolio/`.
- Rails console: `ssh rails-app@YOUR_SERVER_IP "bash -lc 'export PATH=\$HOME/.local/share/mise/shims:\$PATH; cd /srv/estate-portfolio && set -a && . /etc/rails-apps/estate-portfolio.env && set +a && bin/rails console'"`.
- Test without HTTPS on the server itself: set `FORCE_SSL=false` in the env file and restart; remove it afterwards.

## Troubleshooting: the service does not start

As the rails-app user (`sudo -iu rails-app`): `systemctl --user status dev.mise.estate-portfolio.service`, then run it in the foreground
to see the error: `cd /srv/estate-portfolio && set -a && . /etc/rails-apps/estate-portfolio.env && set +a && mise exec -- bundle exec puma -C config/puma.rb`.
If the journal stays empty, Debian keeps it in memory: `sudo mkdir -p /var/log/journal && sudo systemctl restart systemd-journald`,
or read it with `sudo journalctl _UID=$(id -u rails-app) -e`.

## Notes

- Time zone is Europe/Prague in the app; the server clock can stay UTC.
- Only nginx (80/443) and SSH are reachable from outside; Puma listens on a unix socket only; PostgreSQL is not exposed.
- `deploy/Caddyfile` is an unused alternative (Caddy instead of nginx), as are the Kamal/Docker files from the Rails skeleton.
