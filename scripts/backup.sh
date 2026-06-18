#!/usr/bin/env bash
# StayNa nightly database backup → S3 (DB-only; uploads live in S3 already).
# Run by deploy/stayna-backup.timer at 02:30 Asia/Manila, or manually:
#   bash /opt/StayNa/scripts/backup.sh
set -euo pipefail

cd /opt/StayNa

# Load POSTGRES_*, BACKUP_BUCKET, AWS_REGION from the deployment .env.
if [ ! -f .env ]; then
  echo "backup: /opt/StayNa/.env not found" >&2
  exit 1
fi
set -a
# shellcheck disable=SC1091
. ./.env
set +a

: "${BACKUP_BUCKET:?backup: BACKUP_BUCKET is not set in .env}"
: "${POSTGRES_USER:?backup: POSTGRES_USER is not set in .env}"
: "${POSTGRES_DB:?backup: POSTGRES_DB is not set in .env}"

stamp="$(TZ=Asia/Manila date +%Y-%m-%d_%H%M)"
key="s3://${BACKUP_BUCKET}/db/${stamp}.sql.gz"
compose="docker compose -f docker-compose.prod.yml"

echo "backup: dumping ${POSTGRES_DB} → ${key}"
# pg_dump is single-transaction-consistent; pipefail aborts if any stage fails.
# The aws CLI reads AWS_REGION + credentials from the environment / instance role.
$compose exec -T db pg_dump -U "$POSTGRES_USER" "$POSTGRES_DB" \
  | gzip \
  | aws s3 cp - "$key"

echo "backup: OK ${key}"
