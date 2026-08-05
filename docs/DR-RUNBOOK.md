# StayNa — Disaster Recovery Runbook

**Scope:** recover the StayNa production stack (single EC2 host running Postgres +
API + Caddy via Docker Compose) after instance loss or data corruption.

## Objectives

- **RPO (max data loss):**
  - **Database:** ~24h — the nightly 02:30 Asia/Manila backup (`scripts/backup.sh`
    via `stayna-backup.timer`). Run the script more often to tighten it.
  - **Uploads** (proofs / IDs / ticket photos): **~0** — stored in S3
    (`UPLOAD_BUCKET`) with bucket versioning, independent of the host.
- **RTO (time to restore):** provision a new instance + restore the DB ≈ 30–60 min.

## What is durable vs on-box

| Data | Where it lives | Survives box loss? |
|---|---|---|
| Money ledger, users, tenancies (Postgres) | `db` container volume on the host | Only via the nightly S3 dump |
| Payment proofs / IDs / ticket photos | **S3** (`UPLOAD_BUCKET`, versioned) | Yes, independently |
| Let's Encrypt certs | `caddy_data` volume | Re-issued automatically on rebuild |
| Secrets (`/opt/StayNa/.env`) | The host only | **No — keep a copy in a password manager** |

> Keep an offline copy of `/opt/StayNa/.env` (DB password + both JWT secrets).
> Without the JWT secrets existing sessions break; without the DB password the dump
> won't load.

## Recovery procedure (full box loss)

1. **Provision** a new EC2 instance per `DEPLOY.md` Steps 1–2 + "Option A" (Docker).
   Attach the **same IAM role** (S3 read/write on the upload + backup buckets) and
   the Elastic IP; point DNS at it.
2. **Get the code + env:**
   ```bash
   sudo mkdir -p /opt && sudo chown "$USER":"$USER" /opt
   cd /opt && git clone https://github.com/mrl-barua/StayNa.git
   cd StayNa && cp .env.docker.example .env
   # restore the saved secrets + DOMAIN, BACKUP_BUCKET, UPLOAD_BUCKET, AWS_REGION
   ```
3. **Start the stack** (creates an empty DB and runs migrations):
   ```bash
   docker compose -f docker-compose.prod.yml up -d --build
   ```
4. **Restore the database into prod** (safe here only because the box is fresh):
   ```bash
   aws s3 ls s3://$BACKUP_BUCKET/db/                 # find the latest dump
   bash scripts/restore.sh <latest>.sql.gz --target-db boarding_house --force
   docker compose -f docker-compose.prod.yml restart api
   ```
5. **Uploads need no restore** — they already live in S3; the new instance's IAM
   role serves them through the API's `/files/*` endpoints.
6. **Verify:** `curl https://$DOMAIN/health` → `{"status":"ok","db":"up"}`; spot-check
   a tenant SOA and open a payment-proof image in the app.
7. **Re-arm backups:** `systemctl list-timers stayna-backup.timer` (the deploy
   workflow installs it; otherwise see DEPLOY.md §9).

## Corruption-only recovery (host fine, data bad)

Restore into a **scratch** DB first and inspect, then promote during a maintenance
window:
```bash
bash scripts/restore.sh <dump>.sql.gz                  # → boarding_house_restore
# inspect; if good, restore into prod:
bash scripts/restore.sh <dump>.sql.gz --target-db boarding_house --force
```

## Quarterly drill

Run the restore drill in DEPLOY.md §9 (restore latest → scratch DB → row counts).
**A backup you have never restored is not a backup.**
