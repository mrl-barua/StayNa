#!/usr/bin/env bash
# Restore a StayNa DB dump from S3 into a SCRATCH database (never the live DB
# unless --force). Usage:
#   bash scripts/restore.sh <dump-filename> [--target-db NAME] [--force]
#   bash scripts/restore.sh 2026-06-18_0230.sql.gz
set -euo pipefail

cd /opt/StayNa

dump="${1:-}"
target="boarding_house_restore"
force="no"
shift || true
while [ $# -gt 0 ]; do
  case "$1" in
    --target-db) target="${2:?--target-db needs a value}"; shift 2 ;;
    --force) force="yes"; shift ;;
    *) echo "restore: unknown argument '$1'" >&2; exit 2 ;;
  esac
done

if [ -z "$dump" ]; then
  echo "usage: bash scripts/restore.sh <dump-filename> [--target-db NAME] [--force]" >&2
  exit 2
fi

if [ ! -f .env ]; then echo "restore: /opt/StayNa/.env not found" >&2; exit 1; fi
set -a
# shellcheck disable=SC1091
. ./.env
set +a
: "${BACKUP_BUCKET:?restore: BACKUP_BUCKET not set}"
: "${POSTGRES_USER:?restore: POSTGRES_USER not set}"
: "${POSTGRES_DB:?restore: POSTGRES_DB not set}"

if [ "$target" = "$POSTGRES_DB" ] && [ "$force" != "yes" ]; then
  echo "restore: refusing to overwrite the live DB '$POSTGRES_DB' without --force" >&2
  exit 1
fi

compose="docker compose -f docker-compose.prod.yml"
key="s3://${BACKUP_BUCKET}/db/${dump}"

echo "restore: (re)creating database '${target}'"
$compose exec -T db dropdb -U "$POSTGRES_USER" --if-exists "$target"
$compose exec -T db createdb -U "$POSTGRES_USER" "$target"

echo "restore: loading ${key} → ${target}"
aws s3 cp "$key" - \
  | gunzip \
  | $compose exec -T db psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$target"

echo "restore: OK → database '${target}'"
