# StayNa — System Assessment & Phased Roadmap

> **Historical document (superseded).** Written 2026-06-18; the product has moved on — see [`IMPROVEMENTS.md`](./IMPROVEMENTS.md) and the code for current behavior. Known drift:
>
> - Most §3 gaps have since shipped: automated backups + DR runbook (`31b188b`, `247e29c`), pluggable S3 upload storage (`f15ae30`), auth throttling + pinned CORS + prod-gated Swagger (`backend/src/main.ts`), bill void (`POST /bills/:id/void`), Sentry + structured logging (`921c04e`, `6d3a0b4`), and a money-path e2e wired into the deploy gate (`d98b751`, `247e29c`).
> - A2 — describes Ordering as "not begun"; shipped as Phase 3.1 (backend `daddaf4`…`984a5ed`, app `9404157`/`f06a345`).
> - A3 — the over-cap lock flow ("no endpoint, no toggle UI") shipped as Phase 3.3 lock/unlock (`eb1ff83`, `3aff4ec`, `262233b`, app `3e02fe6`).
> - A1 — backend notification delivery (FCM push + email fallback) shipped (`d5b3b42`); the app still doesn't register FCM tokens, so in-app polling remains the bridge.
> - A9/A10 — CI now covers all four surfaces and is blocking (`680098c`, `6ad6012`); admin drill-down, tenant SOA, search/pagination, and the audit log shipped (`64b42ef`).

**Date:** 2026-06-18
**Scope:** Whole system — `backend/` (NestJS + Prisma + PostgreSQL), `app/` (Flutter, owner + tenant), `admin/` (Next.js super-admin), `web/` (Next.js marketing), and infra (Docker + Caddy + EC2 + GitHub Actions).
**Method:** Four parallel deep audits (backend, app, admin/web/design, infra/CI/security) cross-checked against direct reads of the Prisma schema, `PHASE1.md`/`PHASE2.md`, `DEPLOY.md`, the deploy stack, and the 56-commit history. The backend route surface was verified empirically (app booted, all **74 routes** dumped), which disproved two false-positive findings (see [Appendix](#appendix--methodology--evidence)).

> **How to read this doc.** Sections 1–2 are the verdict and the "you are here." Section 3 is the gap analysis the assessment asked for (missing / half-built / improve / remove / risks). Sections 4–5 are the deliverable: a **multi-phase roadmap** sequenced by launch-criticality and a **guided first→last timeline**. Section 6 is quick wins.

---

## 1. Executive summary

StayNa is a **multi-tenant boarding-house management SaaS** for the Philippine market (₱ / Asia-Manila), built in ~1 week by a solo developer and **not yet launched** (the marketing site collects a waitlist). Despite its age, it is **substantially more mature than a prototype** — closer to a polished beta on the dimensions that are hardest to retrofit:

- **Backend (8.5/10 for stage):** 16 modules, 74 routes. Money is `Decimal` end-to-end (no float), multi-tenant ownership is enforced at the service layer on every endpoint checked (no IDOR found), and auth is textbook (rotated, SHA-256-hashed refresh tokens; session revocation; bcrypt; no secret fallbacks). Zero TODO/FIXME/dead code.
- **Flutter app (8/10 for stage):** Both owner and tenant journeys are wired end-to-end to the real API — zero stubs, mock data, or dead widgets. Clean feature-sliced architecture, full light/dark theming, consistent loading/empty/error states, confirm dialogs on destructive actions.
- **Admin (7/10):** Real owner/tier/upgrade management, dark mode, httpOnly-cookie auth that correctly proxies the backend (no duplicated logic).
- **Web (7/10):** Complete, polished marketing landing with privacy/terms.
- **Infra (6/10):** Reproducible Docker Compose stack, auto-HTTPS via Caddy, CI that builds+tests before deploy. The *knowledge* in `DEPLOY.md` is mature; the gaps are in **automation and enforcement**.

**The headline:** the gaps are almost entirely the predictable **"productionization tail"** — not design flaws or correctness holes. The foundation is solid enough to build the rest of Phase 2 on directly. The work ahead clusters into: (a) **launch-blocking hardening** (data durability, security, money-correctness), (b) **trust & delivery** (push notifications, observability, support tooling), (c) **engineering maturity** (CI, tests, doc hygiene), (d) **the unfinished Pro vision** (Ordering, deeper Reporting), and (e) **scale/growth** (HA, self-signup, payment gateway).

**Recommended posture:** **Phase 0 is the launch gate** — once it's done (~2 weeks) the product is safe to put real money and PII through. Everything after happens in early production.

---

## 2. Current state — what's built and working

| Surface | Shipped & working | Maturity |
|---|---|---|
| **Backend** | Auth (JWT access+refresh rotation, bcrypt, session revocation, suspend-kill) · Admin owner-management (create/activate/deactivate/reset-password/set-tier/overdue list/upgrade requests) · Houses → Rooms → RoomItems (inventory) · Tenancy lifecycle (invite→active→move-out, deposit/advance) · Bills (RENT/EXTRA/GUEST, period-dedup) · rent + guest-bill + due-date-reminder crons · Payments (proof upload, accept/reject) · Tickets (categories, status, photos, comment threads) · Guests (CRUD, capacity, per-room/house fees) · Profiles (self-edit + owner-managed ID/address) · Subscription tiers (caps + lock enforced on writes) · **SOA** (ledger JSON + PDF via `pdfmake`, Pro-gated) · **Pro analytics dashboard** · Branding · in-app Notifications · access-controlled Uploads | **High** |
| **Flutter app** | Owner journey (houses→rooms→inventory→tenancies→guests→identity→subscription/usage→upgrade requests→analytics→branding) and tenant journey (my-room→bills→payment-proof submit→tickets→alerts→SOA PDF share→profile) — all wired to the live API | **High (beta)** |
| **Admin** | Owners dashboard (KPIs, table filters, dark mode), create owner, activate/deactivate, reset password, manage subscription/tier, handle upgrade requests | **Good** |
| **Web** | Marketing landing (hero, features, mockups, FAQ, footer), waitlist form (honeypot + validation), privacy & terms, OG image | **Good** |
| **Infra** | Docker Compose prod (Postgres + API + Caddy), auto-HTTPS, network isolation (db/api not exposed), CI build+test+deploy to EC2, documented backup procedure | **Adequate** |

**Build trajectory (56 commits, 2026-06-12 → 06-18):** core → Phase 1 (tiers/guests/profiles) → Phase 2 SOA → branding → marketing → CI/CD → Pro analytics. The two explicitly-deferred Phase-2 subsystems were **Reporting** (analytics dashboard now started) and **Ordering** (not begun).

---

## 3. Gap analysis

Legend — **Severity:** 🔴 Critical · 🟠 High · 🟡 Medium · 🟢 Low **Effort:** S ≤1 day · M a few days · L 1–2+ weeks

### 3A. Missing / not-yet-implemented features

| # | Gap | Sev | Eff | Evidence |
|---|---|---|---|---|
| A1 | **Push / email / SMS notification delivery.** Alerts are in-app DB rows only; the app has no push and **no polling** (alerts refresh only on navigation). For a rent-reminder product this is the #1 functional gap. | 🟠 | L | `due-date-reminders.cron.ts:20` ("FCM is phase-2"); no `firebase`/`nodemailer` deps; `notifications_providers.dart` plain fetches |
| A2 | **Ordering subsystem (food/water/wifi).** The last untouched Phase-2 subsystem — no model, controller, service, route, or screen anywhere. | 🟠* | L | backend: only `water`/`food` example strings; app: no `order`/`catalog` code |
| A3 | **Over-cap "choose active rooms/houses" flow.** Upsell copy literally promises *"lock others to stay within the cap,"* but `locked` is read-only — no endpoint, no toggle UI. | 🟠 | M | `dashboard_screen.dart:172`; `subscription/domain/models.dart:74` |
| A4 | **Bill correction / void path.** Bills can be created but never edited or deleted; a mistyped charge is permanent and flows into SOAs + dashboard. No soft-delete on `Bill`. | 🟠 | M | no `PATCH`/`DELETE` on `bills.controller.ts` |
| A5 | **Rate limiting / brute-force protection.** None on `login`/`refresh`/`register` (all public, unthrottled). | 🟠 | S | no `@nestjs/throttler`; `auth.controller.ts` |
| A6 | **Automated, durable backups.** Backup is copy-paste text in the deploy guide — not committed, not automated; nightly cron depends entirely on the operator. | 🔴 | M | `DEPLOY.md:251` |
| A7 | **Durable upload storage.** Payment proofs / IDs / ticket photos live on the single host's volume; no object storage, offsite copy is manual. Legal/financial evidence at DR risk. | 🟠 | M | `uploads.service.ts:31`; `docker-compose.prod.yml:44` |
| A8 | **Observability.** No error tracking (Sentry/Crashlytics), no metrics, no structured logging (backend logs only in crons; **app has zero logging**), no alerting. Mobile crashes are invisible. | 🟠 | M | no Sentry/logging deps anywhere |
| A9 | **CI for app / admin / web.** Only the backend has CI. No Flutter analyze/test/build, no automated store builds, no admin/web checks. | 🟡 | M | `.github/workflows/deploy.yml` (backend-only) |
| A10 | **Admin support tooling.** Admin can't view an owner's houses/tenants/payments, can't pull a tenant SOA for support, no audit log, no search/pagination on the owners list, can't manage other admins (CLI only). | 🟡 | M | `admin/app/api/*`; `create-admin` is a container CLI |
| A11 | **Owner-wide bills view.** Owners review bills only per-tenant; the dashboard's overdue row is intentionally non-tappable (nowhere to link). | 🟡 | M | `attention_list.dart:8` |
| A12 | **Real e2e / integration tests.** Backend e2e is the default Nest "Hello World" stub; app has no `integration_test/`. No automated coverage of the money path. | 🟠 | M | `test/app.e2e-spec.ts:19` |
| A13 | **i18n / localization.** App is English-only; no `flutter_localizations`, no `.arb` files, currency/date hardcoded. | 🟡 | M | `formats.dart:10`; `pubspec.yaml` |
| A14 | **Waitlist persistence.** Leads aren't stored — forwarded to a webhook/Resend email, or just `console.log`'d if neither env var is set. No DB, no dedup, no funnel analytics. | 🟡 | S | `web/app/api/waitlist/route.ts:107` |
| A15 | **ID-document capture (KYC).** Identity is text-only by Phase-1 design; if scanned IDs are ever required, absent. | 🟢 | M | `tenant_identity_screen.dart:97` |
| A16 | **Self-serve signup + payment gateway.** Owners are admin-provisioned; tier payment is offline/admin-tracked (by design). No gateway, no self-signup, no dunning/proration. | 🟢 | L | by design (`PHASE1.md`) |

\* A2 severity is *if Ordering is still a committed product goal*; it's a deliberate Phase-2 deferral, not an oversight.

### 3B. Half-built / incomplete

| # | Item | Sev | Evidence |
|---|---|---|---|
| B1 | **Notification type-name drift** — schema doc lists `RENT_DUE_SOON`/`RENT_OVERDUE`; cron actually emits `BILL_DUE_SOON`/`BILL_DUE_TODAY`/`BILL_OVERDUE`. Documented names are never emitted. | 🟢 | `schema.prisma:269` vs `due-date-reminders.cron.ts:96` |
| B2 | **Silent state changes** — no notification on guest add/remove, new RENT bill generated, tenancy INVITED→ACTIVE/ARCHIVED, or house/room lock. | 🟢 | `rent-bills.cron.ts` creates bills, never notifies |
| B3 | **`/health` is static** `{status:'ok'}` — liveness only, no DB check; can't drive a readiness probe. | 🟢 | `app.service.ts:6` |
| B4 | **App: `profile_screen` has no read-side loading/error state** — renders `valueOrNull` directly; fields silently blank while `/auth/me` resolves. | 🟡 | `profile_screen.dart:15` |
| B5 | **App: nested async (guests, embedded statement) lacks retry** — bare spinner, error hint with no recovery short of full refresh. | 🟡 | `tenant_detail_screen.dart:271,410` |
| B6 | **App: guest photo is add-time only** — `updateGuest` has no photo param; a wrong photo can't be replaced. | 🟡 | `rooms_repository.dart:212` |
| B7 | **App: `NotificationsRepository.dismiss()` is never called** — swipe only marks-read; the `DELETE` endpoint is dead. Wire it or remove it. | 🟢 | `notifications_repository.dart:37` |
| B8 | **App: dead `Form` key** on the identity screen (no validators). Harmless. | 🟢 | `tenant_identity_screen.dart:27` |

### 3C. Should improve (quality / security / perf / tests)

**Backend**
- 🟠 **Pin CORS** — `app.enableCors()` is wide open (`main.ts:9`). Lower risk than usual (stateless Bearer auth, not cookies) but should be pinned to known origins.
- 🟡 **Gate or disable Swagger `/docs` in production** — full API surface is currently public (`main.ts:17`).
- 🟡 **Add a global exception filter + structured JSON logging + request correlation** (`@Catch`/`ExceptionFilter` absent).
- 🟡 **Add missing indexes:** `BoardingHouse.ownerId` (`schema.prisma:104`) — "list my houses" table-scans — and `RoomItem.roomId` (`schema.prisma:139`).
- 🟠 **Unit-test the payments service** (financial accept/reject is the highest-risk untested code); also `auth`, `tickets`, `notifications`, `uploads`, `branding` have **zero specs**, and **no controller is tested**. Add a `coverageThreshold` floor and wire the `smoke-*.mjs` scripts + a real e2e into CI.
- 🟢 Crons full-table-scan daily (fine at SMB scale; paginate later). `RolesGuard` fails open when no `@Roles` is set — safe today (global JWT guard still applies) but worth a comment.

**App**
- 🟠 **Fix refresh-failure logout** — on a failed 401 refresh the interceptor clears tokens but never invalidates `authControllerProvider`, so the app still believes the user is signed in (`api_client.dart:121`). *(see E1)*
- 🟡 **Add an "Accept payment" confirm dialog** — a money action fires directly on tap (Reject is already gated) (`payment_review_screen.dart:49`).
- 🟡 **`AuthImage`** caches all decoded bytes in-memory for the session with no eviction/disk cache, and interpolates raw paths (`auth_image.dart:14,18`) — memory pressure on long proof lists; URL-encode paths.
- 🟡 **Tests near-absent** (2 files / 9 cases) — add repository, interceptor (single-flight refresh), and money-flow tests.
- 🟡 Dark-mode `success/warning/danger` lack contrast guards; no app-wide `textScaler` clamp (`app_colors.dart:51`). Purge Riverpod state on logout (cross-user image bleed risk). Weak email validation (`login_screen.dart:84`). Payment history fetches-all-then-filters; `roomsOverview` is N+1 — no pagination (`payments_screen.dart:63`, `rooms_providers.dart:13`).

**Admin / Web / Docs**
- 🟡 Owners list needs search / filter / pagination; add support read-views and an admin audit log.
- 🟡 Persist waitlist leads to a DB/CRM with dedup.
- 🟡 **Doc reconciliation:** `DESIGN.md:7` still says "single owner / not a multi-owner SaaS" (superseded by Phase 1); `bill-detail.md` (dated 2026-06-13) omits `GUEST` billing; statements shipped with **no** `statement-of-account.md` spec; `DESIGN.md:33` hardcodes a machine path (`C:\Users\barua\...`). Every dated spec written before 2026-06-15 silently contradicts the shipped product.

### 3D. Should remove

| Item | Note |
|---|---|
| **App dead code** | Essentially none — a dead-code sweep confirmed all core widgets/router helpers are used. Only `NotificationsRepository.dismiss()` is unreferenced (B7) → wire or delete. |
| **Backend dead code** | None found. `grandfather-tiers.ts` / `create-admin.ts` are intentional one-off scripts — keep. Fields that *looked* orphaned (`User.idType/idNumber`, `BoardingHouse.defaultGuestFee`) are actually wired — keep. |
| **Stale `DESIGN.md` single-owner framing** | Rewrite, not delete — it's the architecture record (see 3C docs). |
| **Demo seed in prod** | `prisma/seed.ts` demo owner must never run in production (already documented `DEPLOY.md:168`) — keep the guardrail. |

### 3E. Notable risks & bugs

| # | Risk | Sev | Evidence |
|---|---|---|---|
| E1 | **App: stale authenticated session after a failed token refresh** — user is logged out server-side but the app keeps them on authenticated screens until the next request 401s. | 🟠 | `api_client.dart:121` |
| E2 | **App: upgrade screen crashes for a Pro + over-cap owner** — `options.last` throws `StateError` on the empty upgrade list (Pro is the top tier). | 🟡 | `request_upgrade_screen.dart:32` |
| E3 | **App: fragile `state.extra`-only deep-links** — payment-review and upgrade routes read only `extra`; a cold notification/deep-link tap dead-ends or hard-casts null. Not reachable today, but blocks push/deep-linking. | 🟡 | `payment_review_screen.dart:74`; `app_router.dart:272,382` |
| E4 | **Single EC2 host = SPOF** — Postgres, API, and uploads on one box; no HA, no managed DB. Instance loss = full outage and (without A6) data loss. | 🟠 | `docker-compose.prod.yml`; `DEPLOY.md` |
| E5 | **No bill correction path** (A4 restated) — erroneous charges are irreversible and propagate into financial documents. | 🟠 | — |
| E6 | **Soft-delete inconsistency** — House/Room/Tenancy/Guest soft-delete, but `Bill`/`PaymentSubmission`/`Ticket`/`TicketComment` hard-delete on cascade. A financial system arguably needs payment/bill retention. | 🟡 | `schema.prisma` |
| E7 | **Deploy has no rollback** — `git reset --hard origin/main` + auto-migrate on container start; a bad migration has no automated recovery, and the post-deploy health check is optional. | 🟡 | `deploy.yml:121,135` |

**Strong security baseline (for balance):** rotated/hashed single-use refresh tokens, session revocation on logout, suspended-account kill on refresh, JWT secret via `getOrThrow` (no fallback), global `ValidationPipe({whitelist,transform})` with class-validator on all DTOs, per-upload size + MIME allow-list, path-traversal guard and per-download ownership re-check on file serving, and **no IDOR found** across the endpoints audited.

---

## 4. The phased roadmap

Five phases, ordered by **what must be true before the next thing matters**. The product is **launchable after Phase 0**; Phases 1–2 run in early production; Phase 3 delivers the paid-tier vision; Phase 4 is demand-driven growth.

### Phase 0 — Launch-blocking hardening 🚦 *(the launch gate — do first)*
**Goal:** safe to run real money + PII through a public launch.
**Why first:** these are data-loss, security, and money-correctness exposures that are catastrophic in production and cheap to fix now.

- **0.1 — Automated, version-controlled backups** (DB + uploads → S3, nightly cron, **tested restore**). *(A6, E4)* — **the single most important task; nothing else matters if data can't survive instance loss.**
- 0.2 — **Durable upload storage** → S3/object storage, or guaranteed offsite volume backup + a DR runbook. *(A7)*
- 0.3 — **Auth rate limiting** (`@nestjs/throttler` on login/refresh/register) + **pin CORS** + gate/disable Swagger in prod. *(A5, 3C)*
- 0.4 — **Bill correction/void endpoint** + soft-delete for `Bill`/`PaymentSubmission`. *(A4, E5, E6)*
- 0.5 — **Fix the two app bugs:** refresh-failure logout (E1) and the upgrade-screen crash (E2).
- 0.6 — **Real `/health` readiness** (DB ping) + make the deploy health check mandatory. *(B3, E7)*
- 0.7 — **Payments unit tests + a money-path e2e** (bill → submit → accept → SOA reconciles), replacing the Hello-World stub. *(A12)*
- 0.8 — **Resolve the over-cap promise:** for launch, soften the upsell copy (cheap); schedule the full lock/choose-active flow for Phase 3. *(A3)*

**Exit criteria:** a backup restores cleanly · uploads survive instance loss · auth is throttled & CORS pinned · an erroneous bill can be voided · money-path e2e is green · no known HIGH app crashes.

### Phase 1 — Trust: delivery, visibility, support
**Goal:** users actually receive alerts, you can see failures, and you can support owners.

- 1.1 — **Notification delivery:** FCM (Android) + APNs (iOS) push + email fallback for rent-due/overdue, payment-decided, ticket-updated; client polling/lifecycle refresh as a bridge. Fix deep-links to fetch by id (E3). *(A1)*
- 1.2 — **Observability:** Sentry (backend) + Crashlytics/Sentry (app), structured JSON logging + global exception filter + request correlation, uptime monitor + alerting. *(A8)*
- 1.3 — **Admin support tooling:** read-only owner drill-down (houses/tenants/payments), tenant-SOA-for-support, owners-list search + pagination, admin action audit log. *(A10)*
- 1.4 — Notification correctness: reconcile type names (B1); notify on key state changes (B2).
- 1.5 — App UX fixes: owner-wide bills screen (A11), Accept-payment confirm, nested-async retry (B5), profile read state (B4), wire/remove dismiss (B7).
- 1.6 — Add indexes (`ownerId`, `roomId`); paginate payment history; fix rooms N+1. *(3C)*

**Exit criteria:** a tenant gets a push when rent is due · a crash surfaces in a dashboard within minutes · an admin can answer "why is owner X stuck?"

### Phase 2 — Engineering maturity: CI/CD, tests, docs
**Goal:** change the system without fear; keep docs honest.

- 2.1 — **CI for app/admin/web** (analyze/test/build); `coverageThreshold` floor; wire `smoke-*.mjs` into a CI integration job; automated app builds → internal Play/TestFlight tracks. *(A9)*
- 2.2 — Broaden tests: repositories, AuthInterceptor single-flight, controllers, and the untested backend services (auth/tickets/notifications/uploads/branding). *(3C)*
- 2.3 — App hardening: `AuthImage` eviction + URL-encode, logout state purge, stronger email validation, `textScaler` clamp + status-color contrast. *(3C)*
- 2.4 — **Doc reconciliation:** rewrite `DESIGN.md:7`, update `bill-detail.md` for GUEST billing, add `statement-of-account.md`, remove the hardcoded path. *(3C)*
- 2.5 — Persist waitlist leads (DB/CRM + dedup). *(A14)*

**Exit criteria:** green CI on all four surfaces · a coverage floor that blocks regressions · docs match shipped reality.

### Phase 3 — Pro differentiators: finish the Phase-2 vision
**Goal:** deliver paid-tier value beyond "unlimited scale."

- 3.1 — **Ordering subsystem** (food/water/wifi): schema (catalog item / order / order-line), backend module + Pro-gating, owner enable/manage catalog, tenant order flow, order→bill integration, notifications. *(A2 — the last untouched Phase-2 subsystem)*
- 3.2 — **Reporting depth** beyond the owner dashboard: exportable PDF/CSV reports, occupancy & revenue trends over time, arrears aging, per-house P&L; optional tenant summaries.
- 3.3 — **Full over-cap self-service** lock/choose-active flow (endpoint + UI), if deferred from 0.8. *(A3)*
- 3.4 — ID-document capture / KYC, if the product wants verified identity. *(A15)*

**Exit criteria:** the Pro tier has differentiated, shippable power features; the Phase-2 spec is fully delivered.

### Phase 4 — Scale & growth *(last — demand-driven)*
**Goal:** remove the single-tenant-of-one constraints once traction warrants the cost.

- 4.1 — **Resilience/HA:** managed Postgres (RDS), and **externalize the in-process crons** (queue/scheduler) so the API can run >1 instance — today a hard blocker on horizontal scale (crons double-fire). *(E4)*
- 4.2 — **Self-serve owner signup + payment gateway** (GCash/card) + subscription automation (proration/dunning/receipts) — a deliberate shift from today's admin-provisioned, offline model. *(A16)*
- 4.3 — **i18n/localization** (English + Filipino) and multi-currency if expanding beyond PH. *(A13)*
- 4.4 — Web owner portal / public API / tenant self-declare guests / advanced integrations.

**Exit criteria:** the product scales past one box and one admin doing manual provisioning.

---

## 5. Guided timeline (first → last)

Estimates assume **one focused full-time developer** and include testing. The product is **launchable at the end of Phase 0**; later phases overlap with live operation.

| Order | Phase | Focus | Rough duration | Cumulative |
|---|---|---|---|---|
| **1st** | **Phase 0** | Launch-blocking hardening | ~2 weeks | ~2 wks → 🚀 **LAUNCH** |
| 2nd | Phase 1 | Trust: delivery, visibility, support | ~3 weeks | ~5 wks |
| 3rd | Phase 2 | Maturity: CI/CD, tests, docs | ~2.5 weeks | ~7.5 wks |
| 4th | Phase 3 | Pro differentiators (Ordering, Reporting) | ~5 weeks | ~12.5 wks |
| **last** | **Phase 4** | Scale & growth (HA, self-signup, gateway, i18n) | ~8+ weeks | ~5 months+ |

```mermaid
gantt
    title StayNa — Implementation Timeline (first → last)
    dateFormat  YYYY-MM-DD
    axisFormat  %b %d

    section Phase 0 — Launch gate (FIRST)
    Backups + durable uploads (0.1, 0.2)      :p0a, 2026-06-19, 5d
    Rate limit + CORS + Swagger (0.3)         :p0b, after p0a, 2d
    Bill void + soft-delete (0.4)             :p0c, after p0a, 3d
    Fix app HIGH bugs (0.5)                   :p0d, after p0a, 2d
    Health + money-path e2e (0.6, 0.7)        :p0e, after p0c, 3d
    LAUNCH milestone                          :milestone, mlaunch, after p0e, 0d

    section Phase 1 — Trust
    Push + email delivery (1.1)               :p1a, after p0e, 8d
    Observability (1.2)                       :p1b, after p0e, 4d
    Admin support tooling (1.3)               :p1c, after p1b, 5d
    Notif correctness + UX fixes (1.4-1.6)    :p1d, after p1a, 5d

    section Phase 2 — Maturity
    CI for app/admin/web (2.1)                :p2a, after p1d, 4d
    Broaden tests (2.2)                       :p2b, after p2a, 5d
    App hardening + docs + waitlist (2.3-2.5) :p2c, after p2a, 4d

    section Phase 3 — Pro differentiators
    Ordering subsystem (3.1)                  :p3a, after p2b, 15d
    Reporting depth (3.2)                     :p3b, after p3a, 8d
    Over-cap flow + KYC (3.3, 3.4)            :p3c, after p3a, 6d

    section Phase 4 — Scale & growth (LAST)
    HA + externalized crons (4.1)             :p4a, after p3b, 10d
    Self-signup + payment gateway (4.2)       :p4b, after p4a, 15d
    i18n + web portal (4.3, 4.4)              :p4c, after p4b, 12d
```

**➡️ FIRST thing to implement: `0.1` — automated, version-controlled backups with a tested restore** (paired with `0.2` durable upload storage). Today an EC2 instance failure can erase every payment proof, ID, and the entire money ledger, and the only backup is a copy-paste script no one has run. Nothing else on this list matters if the data can't survive.

**⬅️ LAST thing to implement: `4.2`–`4.3` — self-serve signup + payment gateway and i18n/multi-currency.** These deliberately re-architect the admin-provisioned, offline-payment, PH-only model and only pay off once there's real traction; doing them early would be premature and would compete with the work that earns that traction.

---

## 6. Quick wins (high leverage, ≤1 day each — pull forward into Phase 0)

- Add `@nestjs/throttler` to auth endpoints (A5).
- Pin CORS to known origins; gate Swagger behind auth or env flag (3C).
- Fix the refresh-failure logout (E1) and the upgrade-screen crash (E2).
- Add the `BoardingHouse.ownerId` index (3C) — a core query is table-scanning.
- Reconcile notification type names (B1) and wire-or-delete `dismiss()` (B7).
- Fix `DESIGN.md:7` (single-owner framing) and the hardcoded path at `DESIGN.md:33`.
- Soften the over-cap upsell copy so the UI stops promising an unbuilt flow (A3 / 0.8).

---

## Appendix — methodology & evidence

- **Audits:** four parallel agents (backend · app · admin/web/design · infra/CI/security), each returning structured findings with `file:line` evidence, cross-checked against direct reads of `schema.prisma`, `PHASE1.md`, `PHASE2.md`, `DEPLOY.md`, the deploy stack, and `git log`.
- **Empirical backend verification:** the API was booted and its full Express route table dumped (**74 routes**), which **disproved** two findings that would otherwise have been listed as defects: (a) "SubscriptionModule not mounted" — `GET /subscription` and `POST /subscription/upgrade-request` are present; (b) "`admin/owners/overdue` shadowed by `owners/:id`" — no such `:id` route exists, both resolve correctly. Two schema fields flagged as orphaned (`User.idType/idNumber`, `BoardingHouse.defaultGuestFee`) were confirmed wired and kept.
- **Severity is calibrated to a pre-launch, single-developer, SMB-scale product.** Items like "CORS open" were down-rated from a generic CRITICAL because auth is stateless Bearer (low CSRF surface); items like "manual backups" were up-rated because they're an unrecoverable data-loss path for a money + PII system.
- **What this assessment did not do:** run the test suites, load-test, or perform a live penetration test. Those belong in Phase 0.7 / Phase 1.2.
