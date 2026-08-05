# Deploying the StayNa backend to AWS EC2 (Ubuntu)

This guide deploys the **NestJS API** (`backend/`) with **PostgreSQL** on a single
Ubuntu EC2 instance, fronted by **Caddy** for automatic HTTPS — matching the
hosting decision in `DESIGN.md` (single VPS, Postgres on-box, HTTPS, disk-backed
uploads, nightly backups).

> The Flutter app (`app/`) is **not** deployed here — it's a mobile client. After
> the server is live you point the app at it with
> `--dart-define=API_BASE_URL=https://api.yourdomain.com` at build time.

**Stack facts this guide relies on** (from the repo):
- Node **20.x LTS** (Prisma is pinned to 6.x for Node 20 — do **not** use Node 18 or 22).
- API listens on `PORT` (default `3001`), bound to `0.0.0.0`. Swagger at `/docs`.
- Uploads are written to `UPLOAD_DIR` on local disk and served behind auth — this
  directory **must persist and be backed up**.
- Cron jobs (rent-bill generation, due-date reminders) run **in-process**. Run
  **exactly one** API instance or they double-fire. Timezone must be `Asia/Manila`.

---

## Three ways to deploy — pick one

This repo supports **multiple** deployment methods:

- **Option A — Docker Compose (recommended for VPS):** one command brings up Postgres +
  API + Caddy. Reproducible, no system Node/Postgres to manage. Do **Steps 1–2**
  (launch EC2 + system prep), then jump to **[Option A — Docker Compose](#option-a--deploy-with-docker-compose)** at the bottom and skip Steps 3–10.
- **Option B — Native (PM2):** install Node, Postgres, and Caddy directly on the
  host. More moving parts, but nothing is containerized. Follow **Steps 1–10** in order.
- **Option C — Railway (PaaS):** The easiest fully-managed way. Requires zero server setup. Jump to **[Option C — Deploy with Railway (PaaS)](#option-c--deploy-with-railway-paas)** at the very bottom.

All methods end at the same place: `https://api.yourdomain.com`. If unsure, use Option C for speed or Option A for cost-control on AWS.

---

## 0. Prerequisites

- An AWS account and a key pair for SSH.
- A domain name you can point at the server (e.g. `api.yourdomain.com`). HTTPS via
  Caddy needs a real domain — it won't issue certs for a bare IP.
- These env vars (you'll set them on the server in `backend/.env`):

  | Variable | Example / note |
  |---|---|
  | `DATABASE_URL` | `postgresql://stayna:STRONGPASS@localhost:5432/boarding_house?schema=public` |
  | `JWT_ACCESS_SECRET` | random 32+ byte hex (`openssl rand -hex 32`) |
  | `JWT_ACCESS_TTL_SECONDS` | `900` |
  | `JWT_REFRESH_TTL_DAYS` | `30` |
  | `PORT` | `3001` |
  | `UPLOAD_DIR` | `/var/lib/stayna/uploads` (absolute, outside the repo) |
  | `NODE_ENV` | `production` (gates Swagger off and enables prod-only checks) |
  | `TZ` | `Asia/Manila` |

  > There is **no `JWT_REFRESH_SECRET`** — refresh tokens are random values
  > stored as SHA-256 hashes, not JWTs, so the code never reads one.

---

## 1. Launch the EC2 instance

1. **AMI:** Ubuntu Server 24.04 LTS (x86_64).
2. **Instance type:** `t3.small` (2 GB RAM) is a sane minimum — the TypeScript
   build is memory-hungry. `t3.micro` (1 GB) works only if you add swap (Step 2).
3. **Storage:** 20 GB gp3 root volume (uploads + Postgres grow over time).
4. **Key pair:** select/create one for SSH.
5. **Security group — inbound rules:**
   | Port | Source | Why |
   |---|---|---|
   | 22 (SSH) | **your IP only** | admin access |
   | 80 (HTTP) | 0.0.0.0/0 | Caddy ACME challenge + redirect |
   | 443 (HTTPS) | 0.0.0.0/0 | the API |

   Do **NOT** open 3001 or 5432 to the internet — they stay on localhost.
6. **Elastic IP:** allocate one and associate it with the instance so the IP is
   stable, then point your domain's `A` record at it.

SSH in:
```bash
ssh -i your-key.pem ubuntu@<elastic-ip>
```

---

## 2. System prep

```bash
sudo apt update && sudo apt upgrade -y
sudo timedatectl set-timezone Asia/Manila

# Swap (skip if on t3.small+ with comfortable RAM; required on t3.micro)
sudo fallocate -l 2G /swapfile && sudo chmod 600 /swapfile
sudo mkswap /swapfile && sudo swapon /swapfile
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab

# Optional host firewall (the SG already restricts; ufw is belt-and-suspenders)
sudo ufw allow OpenSSH && sudo ufw allow 80 && sudo ufw allow 443
sudo ufw --force enable
```

---

## 3. Install Node 20, PostgreSQL, git

```bash
# Node 20 LTS via NodeSource
curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
sudo apt install -y nodejs git

# PostgreSQL (Ubuntu 24.04 ships PG 16)
sudo apt install -y postgresql postgresql-contrib
sudo systemctl enable --now postgresql

node -v   # expect v20.x
```

Create the database and a dedicated user (use a strong password):
```bash
sudo -u postgres psql <<'SQL'
CREATE USER stayna WITH PASSWORD 'STRONGPASS';
CREATE DATABASE boarding_house OWNER stayna;
GRANT ALL PRIVILEGES ON DATABASE boarding_house TO stayna;
SQL
```
Postgres listens on `localhost:5432` by default — leave it that way (the API
connects locally). Don't expose it.

---

## 4. Get the code and configure

```bash
sudo mkdir -p /opt && sudo chown ubuntu:ubuntu /opt
cd /opt
git clone https://github.com/mrl-barua/StayNa.git
cd StayNa/backend

# Persistent uploads dir outside the repo
sudo mkdir -p /var/lib/stayna/uploads
sudo chown -R ubuntu:ubuntu /var/lib/stayna
```

Create `backend/.env` (copy the template, then edit real values):
```bash
cp .env.example .env
nano .env
```
Set production values — generate the secret with `openssl rand -hex 32`
(no `JWT_REFRESH_SECRET` — see the note in Prerequisites). `NODE_ENV=production`
is required: it turns Swagger (`/docs`) off and the API refuses to boot with a
`change-me` placeholder secret:
```ini
DATABASE_URL="postgresql://stayna:STRONGPASS@localhost:5432/boarding_house?schema=public"
JWT_ACCESS_SECRET="<openssl rand -hex 32>"
JWT_ACCESS_TTL_SECONDS=900
JWT_REFRESH_TTL_DAYS=30
PORT=3001
UPLOAD_DIR="/var/lib/stayna/uploads"
NODE_ENV=production
TZ="Asia/Manila"
```

---

## 5. Install, migrate, build

```bash
cd /opt/StayNa/backend
npm ci                      # installs dev deps too (needed to build)
npx prisma generate         # generate the Prisma client
npx prisma migrate deploy   # apply migrations to the prod DB (idempotent, no reset)
npm run build               # compiles to dist/  (start:prod runs `node dist/main`)
```

> **Seed data:** `prisma/seed.ts` creates a demo owner (`owner@example.com`) and an
> invite code. That's for local dev — **do not seed production.** Create your real
> owner instead (e.g. add a one-off admin-bootstrap step, or insert via `psql`).

Quick smoke test before daemonizing:
```bash
node dist/main &
sleep 3
curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:3001/v1/notifications/me   # expect 401
kill %1
```

---

## 6. Run it with PM2 (auto-restart + start on boot)

PM2 keeps the **single** API instance alive and restarts it on crash/reboot.

```bash
sudo npm install -g pm2
cd /opt/StayNa/backend
pm2 start dist/main.js --name stayna-api --time
pm2 save
pm2 startup systemd -u ubuntu --hp /home/ubuntu
# ^ run the `sudo env PATH=... pm2 startup ...` line it prints, then:
pm2 save
```
PM2 inherits the working directory, so NestJS reads `backend/.env` correctly.
Useful commands: `pm2 logs stayna-api`, `pm2 restart stayna-api`, `pm2 status`.

> Keep it to **one** PM2 process. Do not enable cluster mode / multiple instances —
> the in-process crons would run multiple times.

---

## 7. HTTPS with Caddy (reverse proxy)

```bash
sudo apt install -y debian-keyring debian-archive-keyring apt-transport-https curl
curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | sudo gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' | sudo tee /etc/apt/sources.list.d/caddy-stable.list
sudo apt update && sudo apt install -y caddy
```

Edit `/etc/caddy/Caddyfile` (same headers as the repo's `Caddyfile`):
```caddy
api.yourdomain.com {
    header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains"
        X-Content-Type-Options "nosniff"
        Referrer-Policy "strict-origin-when-cross-origin"
    }
    reverse_proxy 127.0.0.1:3001
    request_body {
        max_size 12MB        # uploads: tickets/payment proofs (~10MB images)
    }
}
```
```bash
sudo systemctl reload caddy
```
Caddy obtains and renews a Let's Encrypt certificate automatically (your `A`
record must already resolve to the Elastic IP, and ports 80/443 must be open).

Verify from your laptop:
```bash
# Swagger is OFF in production (NODE_ENV=production) — expect 404, not the UI.
# (Set SWAGGER_ENABLED=true temporarily if you ever need it live.)
curl -o /dev/null -w "%{http_code}\n" https://api.yourdomain.com/docs             # 404
curl -o /dev/null -w "%{http_code}\n" https://api.yourdomain.com/v1/notifications/me  # 401
```

---

## 8. Point the mobile app at the server

Build the Flutter app against the live API:
```bash
cd app
flutter build apk --release --dart-define=API_BASE_URL=https://api.yourdomain.com
```
(The default `API_BASE_URL` is the Android-emulator loopback, so the define is required.)

---

## 9. Backups (automated nightly DB dump → S3 + tested restore)

Money/history must survive instance loss — the single most important operational
task. Two halves:

- **Uploads** (payment proofs, IDs, ticket photos) are stored directly in **S3**
  when `UPLOAD_BUCKET` is set (see `.env`), so they're durable on their own — enable
  **bucket versioning** for accidental-delete protection. No file backup needed while
  S3 storage is on. *(If you run with local-disk uploads instead, you must also back
  up the `uploads` volume — see `DR-RUNBOOK.md`.)*
- **Database** is dumped nightly to S3 by a committed script on a systemd timer.

### What's in the repo
- `scripts/backup.sh` — `pg_dump` out of the running `db` container → gzip →
  `s3://$BACKUP_BUCKET/db/<timestamp>.sql.gz`. Reads `/opt/StayNa/.env`.
- `scripts/restore.sh` — pull a dump and load it into a **scratch** DB
  (default `boarding_house_restore`); refuses the live DB unless `--force`.
- `deploy/stayna-backup.service` + `deploy/stayna-backup.timer` — run the backup at
  **02:30 Asia/Manila** nightly (after the 02:00 rent + 03:00 reminder crons).

### One-time host setup
```bash
sudo apt-get install -y awscli
# In /opt/StayNa/.env set BACKUP_BUCKET (+ AWS_REGION), and grant the instance's IAM
# role s3:PutObject/GetObject on it (preferred over static keys). Enable S3 bucket
# versioning + a lifecycle rule to expire old dumps (e.g. 90 days).
```
The deploy workflow installs/refreshes the timer automatically (best-effort; needs
passwordless sudo). To do it by hand:
```bash
sudo cp /opt/StayNa/deploy/stayna-backup.service /opt/StayNa/deploy/stayna-backup.timer /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now stayna-backup.timer
systemctl list-timers stayna-backup.timer      # confirm it's scheduled
```

### Tested restore — run this drill quarterly
A backup you've never restored is not a backup. This never touches prod:
```bash
aws s3 ls s3://$BACKUP_BUCKET/db/                       # list dumps
bash /opt/StayNa/scripts/restore.sh 2026-06-18_0230.sql.gz   # → boarding_house_restore
docker compose -f docker-compose.prod.yml exec -T db \
  psql -U "$POSTGRES_USER" -d boarding_house_restore \
  -c 'SELECT (SELECT count(*) FROM "User") users, (SELECT count(*) FROM "Bill") bills, (SELECT count(*) FROM "PaymentSubmission") payments;'
docker compose -f docker-compose.prod.yml exec -T db dropdb -U "$POSTGRES_USER" boarding_house_restore
```
Full disaster recovery (rebuild the box, restore into prod) is in **`DR-RUNBOOK.md`**.

---

## 10. Redeploying a new version

```bash
cd /opt/StayNa
git pull
cd backend
npm ci
npx prisma generate
npx prisma migrate deploy     # only does anything if there are new migrations
npm run build
pm2 restart stayna-api
pm2 logs stayna-api --lines 50
```

---

## Troubleshooting

| Symptom | Check |
|---|---|
| 502 from Caddy | `pm2 status` (is `stayna-api` online?), `pm2 logs stayna-api` |
| API won't start | `.env` present in `backend/`? `DATABASE_URL` correct? `pm2 logs` |
| DB connection refused | `sudo systemctl status postgresql`; password matches `DATABASE_URL` |
| Cert not issued | `A` record resolves to the Elastic IP? ports 80/443 open? `sudo journalctl -u caddy` |
| Crons firing twice | more than one API process running — `pm2 list`, keep a single instance |
| Wrong due dates / reminder times | server timezone: `timedatectl` should show Asia/Manila; `TZ` in `.env` |
| Build killed (OOM) | add swap (Step 2) or use a larger instance |
| Uploaded images 404 after redeploy | `UPLOAD_DIR` must point outside the repo (`/var/lib/stayna/uploads`), not `./uploads` |

---

## Option A — Deploy with Docker Compose

The recommended path. Postgres + API + Caddy run as containers from
`docker-compose.prod.yml`. **Do Steps 1–2 first** (launch the EC2 instance and the
system prep — timezone, swap, firewall). You do **not** need Steps 3–10. The
container files already in the repo:

- `backend/Dockerfile` — multi-stage build; on start it runs `prisma migrate deploy`
  then `node dist/main`.
- `docker-compose.prod.yml` — the three services + named volumes (DB data, uploads,
  Caddy certs).
- `Caddyfile` — reverse proxy + auto-HTTPS for `{$DOMAIN}`.
- `.env.docker.example` — the env template Compose reads.

### A1. Install Docker

```bash
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker ubuntu        # run docker without sudo
newgrp docker                         # apply the group now (or re-login)
docker --version && docker compose version
```

### A2. Get the code and configure

```bash
sudo mkdir -p /opt && sudo chown ubuntu:ubuntu /opt
cd /opt
git clone https://github.com/mrl-barua/StayNa.git
cd StayNa

cp .env.docker.example .env
nano .env        # set DOMAIN, a strong POSTGRES_PASSWORD, and JWT_ACCESS_SECRET
```
Generate the secret with `openssl rand -hex 32` (there is no `JWT_REFRESH_SECRET`
— see the note in Prerequisites). The API refuses to boot in production with a
`change-me` placeholder left in place. Make sure your domain's `A` record already
points at the Elastic IP before the next step, or Caddy can't issue the certificate.

### A3. Bring the stack up

```bash
cd /opt/StayNa
docker compose -f docker-compose.prod.yml up -d --build
```
That builds the API image, starts Postgres, **runs the migrations automatically**
(the API container's start command), and launches Caddy, which fetches a Let's
Encrypt cert for your domain.

> Building the image on a `t3.micro` (1 GB) can be tight — make sure swap is on
> (Step 2). Or build the image elsewhere and `docker save`/`load` it.

> **Don't seed production.** `prisma/seed.ts` (the demo `owner@example.com`) is for
> local dev only. Create your real owner separately.

### A4. Verify

```bash
docker compose -f docker-compose.prod.yml ps          # all services Up/healthy
docker compose -f docker-compose.prod.yml logs -f api  # watch API + migration output
```
From your laptop:
```bash
# Swagger is OFF in production (NODE_ENV=production in .env) — expect 404.
curl -o /dev/null -w "%{http_code}\n" https://api.yourdomain.com/docs              # 404
curl -o /dev/null -w "%{http_code}\n" https://api.yourdomain.com/v1/notifications/me  # 401
```
Then build the app against it (same as Step 8):
`flutter build apk --release --dart-define=API_BASE_URL=https://api.yourdomain.com`

### A5. Redeploy a new version

```bash
cd /opt/StayNa
git pull
docker compose -f docker-compose.prod.yml up -d --build   # rebuilds API, reruns migrate deploy
docker image prune -f                                     # reclaim old layers
```

### A6. Backups (Docker volumes)

DB and uploads live in named volumes — back up both to S3:
```bash
# DB dump straight out of the running container
docker compose -f docker-compose.prod.yml exec -T db \
  pg_dump -U stayna boarding_house | gzip > /tmp/db-$(date +%F).sql.gz

# Uploads volume -> tarball
docker run --rm -v stayna_uploads:/data -v /tmp:/out alpine \
  tar czf /out/uploads-$(date +%F).tar.gz -C /data .
```
(The volume is named `<project>_uploads`; confirm with `docker volume ls`.) Push both
to S3 on a nightly cron, as in Step 9. Restore: `gunzip -c … | docker compose … exec
-T db psql -U stayna boarding_house` and untar back into the volume.

### Docker troubleshooting

| Symptom | Check |
|---|---|
| `api` keeps restarting | `docker compose -f docker-compose.prod.yml logs api` — usually a bad `DATABASE_URL` or missing env in `.env` |
| Caddy won't get a cert | domain `A` record → Elastic IP? ports 80/443 open in the SG? `… logs caddy` |
| Cert lost after `down` | you removed the `caddy_data` volume — keep it; certs live there |
| Crons firing twice | you scaled `api` — keep it at one replica (no `--scale api=2`) |
| Out of disk | `docker image prune -f` / `docker system df` |

---

## Admin web (owner management)

A separate Next.js app (`admin/`) lets a super-admin create owners and hand over
credentials. It's a thin frontend — it calls the same API and holds no secrets.

### Backend side (one-time, on the API host)

The `ADMIN` role + `User.active` column ship as a migration that the API
container applies automatically on start (`prisma migrate deploy`). After
redeploying the backend, create the first admin **inside the container**:

```bash
docker compose -f docker-compose.prod.yml exec api \
  node dist/create-admin.js admin@yourdomain.com 'a-strong-password' 'Your Name'
```

(Idempotent — re-running updates the password and keeps the user an active admin.)

### Frontend side (Vercel)

1. **New Project** on Vercel → import `github.com/mrl-barua/StayNa`.
2. **Root Directory:** `admin`.
3. Framework preset **Next.js** (defaults are correct).
4. **Environment Variable:** `API_BASE_URL = https://stayna.devmarl.tech`.
5. Deploy. Use the `*.vercel.app` URL, or attach `admin.devmarl.tech` later
   (Vercel → Project → Domains → CNAME `admin` → `cname.vercel-dns.com`).

Sign in at the Vercel URL with the admin account from the step above. See
`admin/README.md` for local development.

---

## Alternatives (not covered step-by-step)

- **Managed DB (Amazon RDS for PostgreSQL):** skip Step 3's Postgres install; set
  `DATABASE_URL` to the RDS endpoint and put the RDS security group ingress to the
  EC2 instance only. More resilient, costs more.
- **Docker Compose:** see [Option A](#option-a--deploy-with-docker-compose) above —
  it's the recommended path.

---

## Option C — Deploy with Railway (PaaS)

Railway is a fully managed platform where you can deploy the backend without managing a server. It automatically detects the `Dockerfile` inside the `backend` folder.

### C1. Create a Database
1. Log in to [Railway](https://railway.app/).
2. Click **New Project** → **Provision PostgreSQL**.
3. Once provisioned, Railway will generate a `DATABASE_URL` internally.

### C2. Deploy the API
1. In the same Railway Project, click **New** → **GitHub Repo**.
2. Select your `StayNa` repository.
3. **Before it deploys (or if the first build fails), change the root directory:**
   - Go to the new API service **Settings**.
   - Under **Build**, set the **Root Directory** to `/backend`.
4. Railway will automatically detect the `Dockerfile` in `/backend` and use it to build and run the app. The `Dockerfile` already handles applying Prisma migrations on startup.

### C3. Set Environment Variables
Go to the API service **Variables** tab and add the following:
- `JWT_ACCESS_SECRET` = (generate a random string, e.g., using `openssl rand -hex 32`)
- `JWT_ACCESS_TTL_SECONDS` = `900`
- `JWT_REFRESH_TTL_DAYS` = `30`
- `NODE_ENV` = `production`
- `TZ` = `Asia/Manila`
- `DATABASE_URL` = `${{ Postgres.DATABASE_URL }}` (Click "Add Reference" and select the Postgres service's `DATABASE_URL`).

### C4. Persistent Uploads (Volumes)
Railway containers have an ephemeral filesystem. If you are uploading images locally (`UPLOAD_DIR`), they will be lost when the container restarts. You must attach a Volume:
1. Go to the API service **Volumes** tab.
2. Click **New Volume** and mount it to `/app/uploads`.
3. Go back to **Variables** and add:
   - `UPLOAD_DIR` = `/app/uploads`

*(Alternatively, you can use S3 by setting `UPLOAD_BUCKET` and AWS credentials instead of a Volume.)*

### C5. Add a Public Domain
1. Go to the API service **Settings**.
2. Under **Networking**, click **Generate Domain** (or add your custom domain).
3. Wait for the new deployment to finish. Your backend is now live at the generated HTTPS URL!

> **Note:** To create the initial admin user, use the Railway CLI: `railway shell` into your API service, then run `node dist/create-admin.js admin@yourdomain.com 'a-strong-password' 'Your Name'`.
