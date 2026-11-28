# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

StayNa is a multi-owner boarding-house management SaaS: a super-admin provisions owners on subscription tiers (FREE / STANDARD / PRO); each owner manages their own houses, rooms and invite-only tenants. `DESIGN.md` is the decision record — architecture and UI rules live there, and any deviation must be recorded there first.

## Project rules

- **Never launch Android emulators on this machine** — the laptop cannot handle them (they crash under load). For running or verifying the Flutter app, use the USB-attached physical Android device (`adb devices`) with `adb reverse tcp:3001 tcp:3001` and `--dart-define=API_BASE_URL=http://127.0.0.1:3001`, since the default base URL `10.0.2.2` only works on emulators.
- **Money history is never hard-deleted.** Tenants, rooms, bills and owner accounts are archived / suspended, not deleted (owners: suspend-only, by design — deleting would orphan tenant ledgers and the audit trail).
- **Before any Flutter UI work, consult the `ui-ux-pro-max` skill** and follow `DESIGN.md` §UI/UX: the Masigla system — radius-28 cards on a toned ground, pills and circles, no borders/dividers/shadows, bottom-tab shells (no drawers) with add actions in the tab bar circle (`ShellAddAction`, no FABs), one accent colour plus butter for money owed, no raw hex or ad-hoc text styles in widgets (use `app/lib/core/theme/` and the shared widgets in `app/lib/core/widgets/`). `design-system/MASTER.md` holds the applied ruleset. Screenshots in `docs/views/` are regenerated with `scripts/capture-views` (a web build in Chrome, never an emulator).
- Toolchain pins (`DESIGN.md` §Toolchain): Flutter 3.44.0 (must match `.github/workflows/ci.yml`), Prisma 6.x (not 7), Riverpod 2.6.x (not 3), Node 20.

## Layout and ports

Monorepo of four independent surfaces — no root package.json; run commands inside each folder.

| Folder | What | Dev port |
|---|---|---|
| `backend/` | NestJS 11 + Prisma + PostgreSQL API | 3001 (Swagger at `/docs`) |
| `app/` | Flutter app, both tenant and owner roles (package name `boarding_house`, intentional) | — |
| `admin/` | Next.js 14 super-admin console | 3000 |
| `web/` | Next.js 14 marketing site + waitlist | 3002 |

Local Postgres is `docker compose up -d db` on host port **5433** (5432/3000 are taken by other projects on this machine).

## Commands

### backend/

```bash
cp .env.example .env && npm install && npx prisma migrate dev   # first-time setup
npm run start:dev
npm run lint                      # eslint --fix
npm test                          # unit tests (*.spec.ts next to source, rootDir src)
npx jest src/bills/bills.service.spec.ts          # single file
npx jest -t "name of test"                        # single test by name
npm run test:cov                  # CI gate — enforces coverageThreshold in package.json
npm run test:e2e                  # test/*.e2e-spec.ts, needs a real "_test" database
npm run create-admin -- admin@example.com 'password' 'Name'   # bootstrap first ADMIN user
npm run smoke:admin               # smoke-*.mjs: need a running dev server on :3001 + seeded DB
```

E2E refuses to run unless `DATABASE_URL` contains `_test` (it TRUNCATEs). Locally, put that URL in `backend/.env.test` (git-ignored; loaded by `test/setup-e2e.ts`, which also runs `prisma migrate deploy`). When adding a Prisma model, add its table to `TABLES` in `test/helpers/db.ts`.

### app/

```bash
flutter pub get
flutter analyze
flutter test
flutter test test/features/auth/auth_controller_test.dart     # single file
flutter test --plain-name "test name"                          # single test
dart run build_runner build --delete-conflicting-outputs       # regenerate Riverpod *.g.dart
flutter gen-l10n                                               # regenerate lib/l10n/gen from the .arb files
adb reverse tcp:3001 tcp:3001; flutter run --dart-define=API_BASE_URL=http://127.0.0.1:3001
```

Generated files (`*.g.dart`, `lib/l10n/gen/`) are checked in.

### admin/ and web/

```bash
npm run dev
npm run lint
npm run build
npm test            # admin only — vitest (BFF auth logic in admin/tests)
npx vitest run tests/api.test.ts   # single file
```

Admin needs `.env.local` with `API_BASE_URL` (server-side only, never `NEXT_PUBLIC_`; dev falls back to `http://127.0.0.1:3001`).

### CI / deploy

`ci.yml` runs per-surface jobs gated on changed paths: app = analyze + test; admin/web = lint + build; backend = `test:cov` against a Postgres service. `deploy.yml` is separate: on pushes to `main` touching `backend/**` it runs build/test/e2e and then deploys the Docker Compose stack (API + Postgres + Caddy) to a single EC2 host — see `DEPLOY.md`. Admin deploys to Vercel with root directory `admin`.

## Architecture

### Backend (`backend/src`)

- One Nest module per domain folder (`bills/`, `payments/`, `tenancies/`, `tickets/`, `ordering/`, …), each controller + service + `dto/`, all registered in `app.module.ts`. Data access goes through the global `PrismaService` (`prisma/`); schema is `backend/prisma/schema.prisma`.
- **Every route is under `/v1`** (global prefix in `main.ts`); only `/health` is unprefixed. Clients pass a bare host and append `/v1` themselves.
- **Auth is deny-by-default.** Three global guards run in order: `AppThrottlerGuard` → `JwtAuthGuard` → `RolesGuard`. Opt out with `@Public()`, restrict with `@Roles(...)`, read the caller with `@CurrentUser()` (`common/decorators/`). Roles: `ADMIN`, `OWNER`, `TENANT`. The guard re-checks `active` on every request, so suspending a user kills live sessions. Access tokens are short-lived JWTs; refresh tokens are random values stored as SHA-256 hashes (there is no refresh JWT secret).
- `ValidationPipe({ whitelist: true, transform: true })` is global — undeclared DTO fields are silently stripped, so new request fields need a decorated DTO property.
- **Cron jobs** (`*.cron.ts`: rent bill generation, template bills, due-date reminders, …) must wrap their body in `withCronLock` (`common/cron-lock.ts`, Postgres advisory lock) so only one API instance runs each job. Dates/cron are Asia/Manila (`TZ`, `bills/manila-date.ts`); currency is PHP.
- **Bill status is derived**, not stored as truth: unpaid → partial → paid from the sum of accepted `PaymentSubmission`s, overdue past the due date (`bills/bill-status.ts`). Partial payments are first-class.
- **Tier caps** live in `subscription/tier-config.ts`; call `tierCaps()` rather than reading the map. Owners over cap get houses/rooms locked rather than deleted.
- **Audit log** is one append-only `AuditLog` table fed by two action maps: `OwnerAuditAction` (`common/audit.ts`, owner money-path actions) and `AuditAction` (`admin/admin.service.ts`). Mutating admin and money-path actions should write an entry.
- Uploaded images (payment proofs, ticket photos) are private: served through auth-checked endpoints in `uploads/`, never as static files.
- Env is validated at boot (`env.validation.ts`); Swagger is off in production unless `SWAGGER_ENABLED=true`; CORS is an allowlist from `CORS_ORIGINS` (unset blocks all cross-origin).

### Flutter app (`app/lib`)

- `features/<name>/{domain,data,application,presentation}`: models → repository (Dio calls) → Riverpod providers/controllers (codegen, `*.g.dart`) → screens/widgets. Shared code is in `core/`.
- One app, two shells: after login the JWT role routes to the tenant or owner shell via go_router (`core/router/app_router.dart`, `role_shell.dart`).
- `core/api/api_client.dart` owns networking: `API_BASE_URL` dart-define (host only; `/v1` is appended there), tokens in secure storage, and a `QueuedInterceptor` doing single-flight refresh on 401. A 4xx from refresh signs the user out; network/5xx errors must not. Use `apiErrorMessage(e, context.l10n)` for user-facing errors. Release builds throw at startup if `API_BASE_URL` was not set.
- i18n is English + Filipino: add every user-facing string to both `lib/l10n/app_en.arb` (template) and `app_fil.arb`, then `flutter gen-l10n`.

### Admin console (`admin/`)

Backend-for-Frontend: the browser only calls this app's own `/api/*` route handlers, which proxy to the NestJS API server-side and keep the JWT in `httpOnly` cookies with refresh-on-401 rotation (`lib/api.ts`). No token reaches client JS. Mutating `/api/*` calls get a same-origin `Origin` check. `middleware.ts` gates pages (not `/api`) on session presence; client components use `lib/client-fetch.ts`. A new admin feature therefore needs three pieces: a backend `admin/` endpoint, a BFF route under `app/api/`, and the UI.

### Web (`web/`)

Static marketing site; the only server logic is the waitlist form, which posts to the backend `/waitlist` (or a webhook / Resend — see `web/.env.example`).

## Further docs

`docs/PHASE1.md`–`PHASE3.md` (tier and feature roadmap), `docs/IMPROVEMENTS.md` (running checklist), `ASSESSMENT.md`, `DEPLOY.md`, `docs/DR-RUNBOOK.md` (backup/restore, `scripts/`), `docs/PLAY-STORE.md` (release signing and the Play internal-track workflow).
