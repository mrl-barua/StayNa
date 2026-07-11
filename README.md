# Boarding House Management System

Multi-owner boarding house management SaaS — admin-provisioned owners on subscription tiers, each managing their own boarding houses and invite-only tenants.
See [DESIGN.md](DESIGN.md) for the full decision record — all architecture and
UI rules live there.

## Structure

- `backend/` — NestJS + Prisma + PostgreSQL API
- `app/` — Flutter app (single app, role-based tenant/owner shells)
- `admin/` — Next.js super-admin console (owner management, tiers, invites)
- `web/` — Next.js marketing/landing site
- `docker-compose.yml` — local dev Postgres

## Local development

```bash
# 1. Database
docker compose up -d db

# 2. Backend
cd backend
cp .env.example .env
npm install
npx prisma migrate dev
npm run start:dev      # http://localhost:3001, Swagger at /docs

# 3. App
cd app
flutter pub get
flutter run
```
