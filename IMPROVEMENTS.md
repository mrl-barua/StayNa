# StayNa — Improvements Checklist

**Date:** 2026-07-05 · **Audited at:** `main` @ `3f9fad4` (clean tree, in sync with `origin/main`)
**Method:** four parallel deep code audits (backend · Flutter app · admin web · landing page), cross-checked against `ASSESSMENT.md` (2026-06-18), `PHASE1–3.md`, and git history. Every item below was verified against the current code — items from the old assessment that are already fixed (throttling, CORS, backups, Sentry, CI, bill void, ordering, arrears, lock/unlock…) are **not** repeated here.

**Legend:** `[HIGH]` do before/at launch · `[MED]` soon after · `[LOW]` when convenient. File paths are evidence pointers.

---

## 0) Start here — highest leverage across the whole product

> **Status 2026-07-05 (same day, later):** all ten HIGH items below were addressed; 9 are fully fixed (verified: backend 316 tests + coverage floor, app `flutter analyze` clean + 117 tests, admin lint+build, web build). The rebrand item is half-done: the stash is **rescued** (branch `stash-rescue/teal-brand-refresh-2026-06-14` + patch backup), but the teal-vs-blue decision and the actual reland remain. Two operator follow-ups: apply the two new Prisma migrations when the local/prod DB is up (`npx prisma migrate deploy`), and generate the Android release keystore per `app/README.md`.

> **Status 2026-07-05 (evening) — multi-agent implementation run, committed to `main`:** Wave 1 landed and verified (backend `nest build` + **367 jest tests** with coverage floor; app analyze clean + **130 tests**; admin lint+build; web lint+build).
> **Done:** §1 *Fix* — every item EXCEPT the invite-registration race (auth module, wave 2) and a full upload-GC job (cheap orphan fixes landed); plus `GET /payments/:id`, typed `UPGRADE_REQUESTED` + admin notification access, DTO MaxLength for non-auth modules. §2 *Fix* — all items; plus portrait lock, minSdk 23, brand hygiene, unknown-route screen, badge fix, release URL fail-fast, and (from the interrupted wave 2) **house edit wiring** and **client-side search** on rooms/owner-bills. §3 — all *Fix* items, the security batch (Next 14.2.35, headers, noindex, origin check, XFF, logout revocation, prod hard-fail), owner-detail actions, edit-owner dialog, audit Who column, shared `clientFetch`, README. §4 — all *Fix* items, robots/sitemap/JSON-LD/404/download/manifest, waitlist rate-limit + caps, AA contrast pass, brand-hex centralization, feature copy, link/menu mechanics, Reveal-in-view, Vercel Analytics. §5 — CI is now **blocking** (add branch protection on GitHub).
> **Wave 2 — COMPLETED after the limit reset (2026-07-06, committed `4dbab68` + `ca474d2`; backend 414 tests / 36 suites, app analyze clean + 139 tests):** all §1 *Security* items (helmet, magic-byte upload sniffing, JwtAuthGuard active check, boot config validation, Swagger gating + DEPLOY.md, per-email login throttle, invite race → 409, dummy-hash compare, auth DTO caps, waitlist create-if-absent, seed prod guard) plus graceful shutdown, Prisma P2002/P2025 → 409/404 mapping, FK indexes (migration `20260705020000`), compose log rotation, Caddy HSTS/nosniff/Referrer-Policy; the full admin backend contract (owners status/tier/sort filters, `PATCH /admin/owners/:id`, CREATE_OWNER/UPDATE_OWNER audit + actor payload — the shipped admin UI is now fully functional); and the entire §2 app UX/quality pass (refreshable empty states ×14 screens, ErrorBanner sweep ×11 forms, notification-dismiss confirm, chart tooltips + y-axis, TextStyle cleanup, success snackbars, non-blocking logout, formatPeso 0-or-2 decimals, autovalidate, AuthImage cacheWidth, profile About/Help/Terms/Privacy rows, branded native splash, dead-code removal, DashboardScreen relocation, shared section widgets, findById via `GET /payments/:id`). **Known limitation:** `custom_lint` is enabled but its CLI crashes on this toolchain (riverpod_lint 2.x caps analyzer at ^7.0.0, which can't parse Dart 3.12 dot-shorthand AST in sentry_flutter) — zero riverpod-lint findings means *tool inoperable*, not clean; revisit with the Riverpod 3 migration. **Operator follow-ups:** `npx prisma migrate deploy` (three unapplied migrations: `20260705000000`, `20260705010000`, `20260705020000`), Android release keystore, GitHub branch protection for the now-blocking CI, enable Vercel Web Analytics.
> **Deliberately deferred (need your decision/resources):** teal rebrand (§0), onboarding coach-marks/FAQ, FCM app integration (Firebase project), pagination overhaul, i18n groundwork, email verification, recurring billing, deposit settlement, account deletion, analytics-account enablement, social proof + Messenger/Viber links, launcher-icon regeneration, §6 roadmap.
> **Wave 3 — 2026-07-10 (five parallel agents, uncommitted working tree):** backend `mustChangePassword` rotation + forced-change flow in the app, per-device logout, FCM device-handoff guard (+10/min throttle), `GET /admin/stats`, admin invite lookup/void, money-path audit logging (accept/reject/void/rent-edit/archive, in-transaction), `ReminderLog` dedup table (+backfill migration), maintenance/retention cron, advisory-lock wrapping on all crons, bills `from`/`to`/`houseId` + tenancies `q` filters, owner invite list/revoke; app search on owner tickets/notifications/pending payments + BrandController/lifecycle/form tests; admin change-password UI, Pending/Handled toggle, stats KPIs, 12 h session cap + prod `__Host-` cookies, Inter via `next/font`, favicon; web 2 KB favicon, OG brand fonts, README rewrite. **Verified:** backend build + **468 jest tests / 39 suites** (was 414/36); app analyze clean + **162 tests** (was 139); admin lint+build; web lint+build (runtime-checked OG/icon). **Operator follow-ups:** two new migrations to apply (`20260710000000_user_must_change_password`, `20260710010000_reminder_log`) via `npx prisma migrate deploy`; admin deploy logs existing sessions out once (new cookie names).
> **Wave 4 — 2026-07-10 (four parallel agents, uncommitted working tree; note: commits `2499f7c`/`2ec8e0a` were made mid-run by an outside session under `mrl-barua`, sweeping wave-3 + some in-flight wave-4 work into history):** **house archive end-to-end** (backend `POST /houses/:id/archive` + `BoardingHouse.archivedAt` migration `20260710030000`, occupancy 409s, `ARCHIVE_HOUSE` audit, vacancy exclusion, archived-house creation guards; app confirm-gated archive action + badge + tests); gov-ID/address **active-tenancy scoping hole closed** (archived-tenancy profile edit → 409); tickets `houseId` filter; `INVITE_CODE_TTL_HOURS`; `RoomItem.photoPath` dropped (migration `20260710020000`); notification delivery **retry with backoff**; **upload-orphan GC cron** (04:30 Manila, lock-wrapped, local-driver only); **SQL aggregation** for dashboard summary + admin owner-detail; coverage floors ratcheted to 57–61%; smoke scripts wired/retired; admin **first test suite** (vitest, 21 tests: apiFetch refresh + login role-gate) + suspend-only lifecycle doc. **Verified:** backend `nest build` + **547 jest tests / 42 suites** with new floors (was 468/39); app analyze clean + **170 tests** (was 162); admin lint+build+test. **Operator follow-ups:** two more migrations for the next `npx prisma migrate deploy` (`20260710020000_drop_room_item_photo_path`, `20260710030000_house_archived_at`).
> **Wave 5 — 2026-07-10/11 (seven parallel agents in three batches, uncommitted working tree):** **recurring utility billing** (`BillTemplate` house-wide or per-tenancy, owner CRUD under `/houses/:houseId/bill-templates`, monthly template-bills cron mirroring the rent cron — lock-wrapped 02:30 Manila, waive semantics, race-safe partial uniques, migration `20260710040000`; also fixed a latent EXTRA-bill unique-index collision); **deposit/advance settlement at move-out** (no schema change — applications recorded as ACCEPTED payment rows with sentinel `proofPath='deposit-settlement'`, oldest-due-first, ghost-void-aware, remainder audited as refund-due in `ARCHIVE_TENANCY`; app checkbox in the move-out dialog + sentinel-aware payment rendering); **email verification, soft** (`POST /auth/verify-email` / `resend-verification` / `change-email` typo-fix path mirroring the reset-code design, `emailVerified` in login/me, migration `20260710060000`; app verify screen with resend cooldown + unverified profile row); **account deletion** (password-confirmed `DELETE /auth/account`, 409 preconditions for active tenancies, PII anonymized + email tombstoned + sessions revoked + ledger preserved per the privacy policy, `DELETE_ACCOUNT` audit; app type-DELETE-to-confirm flow); **cursor pagination end-to-end** on owner/tenant bills, both ticket lists, owner tenancies, orders, catalog, notifications (shared `common/pagination.ts`, payments envelope `{items, nextCursor}`, filters composed; app cursor notifiers + load-more footers preserving refresh/empty/search/failed-loadMore conventions — the changed `.g.dart` files are hand-written to generator-exact shape, riverpod codegen still broken on this toolchain); **app-update gate** (against the pre-existing `GET /meta/app-version`: blocking screen below `minBuild`, one-time-per-version prompt below `latestBuild`, failure-silent); **l10n groundwork** (`flutter_localizations` + tracked `gen-l10n` output in `lib/l10n/gen`, **139 ARB keys** incl. ICU plurals; core widgets/validators/formats/nav + auth, profile, notifications fully migrated — bills/payments/rooms/tickets/dashboard/ordering still hardcoded English, migrate feature-by-feature for the Filipino pass); **backend `strict: true`** (full strict incl. `noImplicitAny` — fallout was 65 DTO definite-assignment markers + 1 spec cast, zero money-path issues, no behavior change). **Verified:** backend `nest build` + **633 jest tests / 44 suites** + coverage floors (was 547/42); app `flutter analyze` clean + **211 tests** (was 170); admin untouched this wave. **Operator follow-ups:** two more migrations for the next `npx prisma migrate deploy` (`20260710040000_bill_templates`, `20260710060000_email_verification_and_deletion` — **six pending total**); optional update-gate envs `APP_MIN_BUILD`/`APP_LATEST_BUILD`/`APP_DOWNLOAD_URL` documented in `.env.example`.
> **Wave 7 — 2026-07-11 (six parallel agents in two batches, committed):** **subscription lifecycle** (downgrade requests via the existing queue, cancel-at-period-end + auto-downgrade cron + over-cap auto-lock, FREE-tier website redirect — §7 + the §6 auto-lock piece, migration `20260711130000`); **per-payment receipt PDFs** (§1); **per-tenancy payment terms** (grace days respected by every overdue site + reminders, migration `20260711140000`, §7); **admin account management UI** (§3 self-service complete); **API `/v1` cutover** (§1); **`docs/PLAY-STORE.md`** + doc-reconciliation close-out (§5/§7). **Verified: builds only** — backend `nest build`, app `flutter analyze` clean, admin lint+build, web lint+build. **Test suites were deliberately NOT run this wave** (dev-only workflow): existing specs were minimally updated where behavior intentionally changed (`admin.service.spec`, `maintenance.cron.spec`, admin vitest URL assertions, both e2e specs' `/v1` paths), but run backend jest + `flutter test` + admin vitest before trusting the suite counts. **Operator follow-ups:** two more pending migrations (`20260711130000_subscription_lifecycle`, `20260711140000_payment_terms`) for the next `npx prisma migrate deploy` — check `npx prisma migrate status` for the full backlog; deployed mobile clients must be rebuilt (the API moved to `/v1` with no legacy alias).

- [ ] **[HIGH] Decide + land the teal rebrand.** ~~Rescue the stash~~ ✅ rescued 2026-07-05: the 2026-06-14 refresh (44 files) now lives on branch `stash-rescue/teal-brand-refresh-2026-06-14` (stash itself also kept). Its base is ~100 commits behind — relanding will conflict (`DESIGN.md` rewritten 2026-06-22; `app_theme.dart`, `login_screen.dart`, `pubspec.yaml` diverged). **Still to do:** decide teal `#0D9488` as default vs keep blue `#0095F6` (per-owner branding presets shipped meanwhile; teal exists as custom swatch `#0E7C6B` in `app_palettes.dart`). If teal wins: amend `design-system/MASTER.md` first (docs-first rule), then land app → admin → landing.
- [x] **[HIGH] Local toolchain drift** — ✅ Fixed 2026-07-05: laptop Flutter upgraded to the CI-pinned **3.44.0 / Dart 3.12** (tag checkout + cache re-bootstrap); `flutter pub get`, `analyze` (0 issues) and the full test suite pass with zero repo churn. `DESIGN.md` §Toolchain pins updated.
- [x] **[HIGH] Backend: `GET /rooms/vacancies` platform-wide leak** — ✅ Fixed 2026-07-05: scoped to the houses of the owner behind the caller's ACTIVE tenancy (no tenancy → empty), locked houses/rooms excluded; +4 regression tests. `backend/src/rooms/rooms.service.ts`
- [x] **[HIGH] Backend: voided RENT/GUEST bills resurrected by the cron** — ✅ Fixed 2026-07-05: `createBillIfAbsent` pre-checks `(tenancyId, type, period)` ignoring `voidedAt` (waive semantics; covers RENT + GUEST — both live in the same cron), P2002 kept as race backstop; +2 tests. `backend/src/bills/rent-bills.cron.ts`
- [x] **[HIGH] Auth lifecycle: forgot/change password** — ✅ Fixed 2026-07-05, end to end. Backend: `POST /auth/change-password` (revokes all sessions, returns fresh login-shaped pair), `POST /auth/forgot-password` (6-digit code, SHA-256 at rest, 15-min TTL, emailed via the existing env-gated SMTP driver, no existence oracle), `POST /auth/reset-password` (generic 400, 5-attempt cap, single-use, revokes sessions) — all login-throttled, +12 tests, migration `20260705010000_password_reset_codes` (**apply with `migrate deploy` when the DB is up**). App: "Forgot password?" on login → `/forgot-password` 2-step screen; Profile → "Change password" → `/profile/change-password`; token pair persisted like login; +5 repo tests.
- [x] **[HIGH] Admin: non-admin login receives admin cookies** — ✅ Fixed 2026-07-05: cookies are set only after the `role === "ADMIN"` check; non-admin branch clears any stale session; missing-token 200s no longer set garbage cookies. `admin/app/api/auth/login/route.ts`, `admin/lib/api.ts`
- [x] **[HIGH] Admin: refresh race force-logout** — ✅ Fixed 2026-07-05, both sides: backend refresh tokens now have a **10 s reuse grace window** (`RefreshToken.rotatedAt`, migration `20260705000000_refresh_token_rotated_at`; first use stamps + issues, in-grace reuse issues another pair, past-grace reuse burns the row → 401), and the admin BFF only clears the session on definitive 401/403 (5xx/network keeps cookies). `backend/src/auth/auth.service.ts`, `admin/lib/api.ts`
- [x] **[HIGH] Landing: placeholder Privacy & Terms** — ✅ Fixed 2026-07-05: both pages rewritten with real, product-accurate content (RA 10173 rights + NPC, processor list, ledger-retention rule, owner↔tenant visibility; terms cover invite-only accounts, offline ₱ tiers, proof-review disclaimer, PH governing law), template banner gone, effective date July 5 2026; `npm run build` green. `web/app/privacy/page.tsx`, `web/app/terms/page.tsx`
- [x] **[HIGH] App release readiness** — ✅ Fixed 2026-07-05: iOS `NSCameraUsageDescription` + `NSPhotoLibraryUsageDescription` added; Android release signing wired to git-ignored `android/key.properties` with an explicit debug-fallback warning; keystore generation documented in `app/README.md` (**generating the actual keystore is a user action**). `app/ios/Runner/Info.plist`, `app/android/app/build.gradle.kts`
- [x] **[HIGH] App: cold-start offline → login screen** — ✅ Fixed 2026-07-05: transient restore errors now hold on `/splash` with the standard `ErrorRetryView` + retry (and a confirm-gated Log out escape hatch); genuine 401 still signs out; redirect logic extracted to a testable `authRedirect()`; +16 tests (controller, redirect table, splash widget). `app/lib/features/auth/`, `app/lib/core/router/app_router.dart`

---
    
## 1) Backend (NestJS API)

### Fix — bugs & correctness

- [x] **[MED]** ~~Move-out leaves ghost bills~~ ✅ 2026-07-05: cron skips post-`moveOut` periods; `archive()` voids future-dated unpaid RENT/GUEST bills ("Tenancy archived").
- [x] **[MED]** ~~Occupancy semantics disagree~~ ✅ 2026-07-05: every read (rooms, houses, vacancies, tenancies/me, dashboard) now counts tenancies + active guests via the shared occupancy helper.
- [x] **[MED]** ~~Payment accept/reject race~~ ✅ 2026-07-05: conditional `updateMany({ id, status: PENDING })` → 409 "already been decided"; notify only after the transition.
- [x] **[MED]** ~~Capacity check races~~ ✅ 2026-07-05: tenancy/guest creates run SERIALIZABLE with one P2034 retry (`common/serializable-transaction.ts`).
- [x] **[MED]** ~~Invite-registration race~~ ✅ 2026-07-06: invite consumed conditionally inside the transaction (409 on reuse); email P2002 → 409.
- [x] **[MED]** ~~`PATCH /rooms/:id` capacity floor~~ ✅ 2026-07-05: 409 when lowering below current occupants.
- [x] **[LOW]** ~~Arrears `tenantName: null`~~ ✅ 2026-07-05: falls back to `tenancy.tenantName`.
- [x] **[LOW]** ~~`GET /bills/owner` hides moved-out debtors~~ ✅ 2026-07-05: ARCHIVED tenancies included; payload carries `tenancy.status` for labeling.
- [x] **[LOW]** ~~Order owner-cancel non-atomic~~ ✅ 2026-07-05: `voidBill` joins the order-flip transaction (mirrors confirm).
- [x] **[LOW]** ~~Upload orphans~~ ✅ 2026-07-05 (the actionable parts): storage `delete` primitive, old avatar reclaimed on replace, blobs reclaimed on failed payment/ticket creates. ◐ A periodic GC job for pre-existing orphans/hard-deletes is still open.
- [x] **[LOW]** ~~Admin notifications + raw `UPGRADE_REQUESTED`~~ ✅ 2026-07-05: controller allows ADMIN; fan-out goes through the typed `NotificationsService.create` path.
- [x] **[LOW]** ~~`voidBill` concurrent voids~~ ✅ 2026-07-05: transition is a conditional update inside the transaction — auto-reject notifications fire exactly once.
- [x] **[LOW]** ~~`refresh()` delete-then-issue is non-atomic; concurrent reuse 500s (P2025)~~ ✅ Largely superseded 2026-07-05 by the grace-window rework: first use is transactional, in-grace concurrent reuse now succeeds by design. (Only an exotic past-grace concurrent-delete P2025 edge remains.) `auth/auth.service.ts`
- [x] **[LOW]** ~~`CreateExtraBillDto.dueDate` accepts offset datetimes~~ ✅ 2026-07-05: strict plain `YYYY-MM-DD` regex + impossible-date rejection.

### Security

- [x] **[MED]** ~~No helmet/security headers; uploads trust client Content-Type~~ ✅ 2026-07-06: helmet wired (CSP off for dev Swagger), Caddy sends HSTS/nosniff/Referrer-Policy, uploads validated by JPEG/PNG/WEBP magic bytes.
- [x] **[MED]** ~~Suspension doesn't touch live access tokens~~ ✅ 2026-07-06: `JwtAuthGuard` checks `active` per request → 401 for suspended/deleted users.
- [x] **[MED]** ~~No config validation at boot~~ ✅ 2026-07-06: `env.validation.ts` requires `DATABASE_URL` + `JWT_ACCESS_SECRET`, rejects `change-me` placeholders in production; dead `JWT_REFRESH_SECRET` removed from every operator template.
- [x] **[MED]** ~~Swagger public on the PM2 path~~ ✅ 2026-07-06: `/docs` only when non-production or `SWAGGER_ENABLED=true`; DEPLOY.md Option B template + §7 verification updated.
- [x] **[MED]** ~~Rate limiting IP-keyed only~~ ✅ 2026-07-06: `AppThrottlerGuard` keys login/forgot/reset by normalized email (IP fallback), 5/min kept — CGNAT-safe.
- [x] **[LOW]** Government ID / permanent-address exposure — ◐ scoping done 2026-07-10: owner reads null the fields on non-ACTIVE tenancies, and the last hole (`ProfilesService.updateTenantProfile` letting an owner of an ARCHIVED tenancy update + read them back) now 409s; tests added. Encryption-at-rest still open (key-management/operator decision). `tenancies/tenancies.service.ts`, `profiles/profiles.service.ts`
- [x] **[LOW]** ~~CSV formula injection~~ ✅ 2026-07-05: `csvSafe()` prefixes `=`/`+`/`-`/`@` cells (house + tenant names).
- [x] **[LOW]** ~~Login timing oracle~~ ✅ 2026-07-06: dummy bcrypt compare for unknown emails; identical error.
- [x] **[LOW]** ~~`POST /notifications/devices` re-points any known FCM token~~ ✅ 2026-07-10: device-handoff semantics (other-user row deleted, fresh row for caller) + `@Throttle` 10/min on the endpoint; idempotent for the same user.
- [x] **[LOW]** ~~`prisma/seed.ts` no production guard~~ ✅ 2026-07-06: throws when `NODE_ENV === 'production'`.
- [x] **[LOW]** ~~Free-text fields lack `@MaxLength`~~ ✅ 2026-07-05/06: caps swept across bills/payments/tickets/tenancies/rooms/houses/guests (wave 1) and auth DTOs (wave 2).
- [x] **[LOW]** ~~Waitlist upsert overwrites leads~~ ✅ 2026-07-06: create-if-absent; existing email → success without modifying the stored lead.

### Add — missing features

- [x] **[MED]** ~~`mustChangePassword` rotation for admin-issued temp passwords~~ ✅ 2026-07-10: User flag (migration `20260710000000`), set on create-owner/reset-password, cleared on change/reset-password, surfaced in login/`me`; the app funnels flagged users to `/profile/change-password` before the shell (tolerant read — absent key = false).
- [x] **[MED]** ~~Email verification at registration~~ ✅ 2026-07-11 (soft): `verify-email`/`resend-verification` (6-digit hashed codes, 15-min TTL, attempt-capped, no oracle, email-keyed throttle) + `change-email` typo-fix path (only while unverified); `emailVerified` surfaced in login/me; never blocks signup/login (SMTP env-gated). Migration `20260710060000`.
- [x] **[MED]** ~~Pagination on the unpaginated lists~~ ✅ 2026-07-11: cursor pagination (payments envelope `{items, nextCursor}`, shared `common/pagination.ts`) on owner+tenant bills, both ticket lists, owner tenancies, orders, catalog, notifications (hard-cap replaced by a real cursor + `unread` filter); existing filters composed; derived-status bills scan raw batches until filled. App updated in the same pass (bare-array → envelope was breaking).
- [x] **[MED]** ~~Recurring non-rent billing~~ ✅ 2026-07-11: `BillTemplate` (house-wide fan-out to ACTIVE tenancies or tenancy-scoped; amount + dueDay 1–28; deactivate-not-delete), owner CRUD (audited, archived-house 409), monthly template-bills cron mirroring the rent cron (lock-wrapped, waive semantics on voided template bills, P2002 race backstop). Meter readings not built — fixed-amount templates only. Migration `20260710040000`.
- [x] **[MED]** ~~Deposit/advance settlement at move-out~~ ✅ 2026-07-11: `applyDeposit`/`applyAdvance` on archive — held pots consumed against outstanding bills oldest-due-first inside the archive transaction as ACCEPTED payment rows (sentinel `proofPath='deposit-settlement'`; SOA/bill-status consume them for free), ghost-voidable bills excluded, remainder = refund-due in the `ARCHIVE_TENANCY` audit + response; app move-out checkbox with outstanding-total hint. All-or-nothing per pot (no partial amounts).
- [x] **[MED]** ~~Broaden audit logging~~ ✅ 2026-07-10: money-path actions audited in-transaction with actor — `ACCEPT_PAYMENT`, `REJECT_PAYMENT`, `VOID_BILL`, `UPDATE_RENT` (from/to), `ARCHIVE_TENANCY`, plus `VOID_INVITE_CODE` (admin). Shared `common/audit.ts` helper matches the admin AuditLog shape.
- [x] **[LOW]** ~~Search/filter beyond status enums~~ ✅ done 2026-07-10: tenant-name `q` on owner tenancies, `from`/`to` (strict `YYYY-MM-DD`) + `houseId` on `GET /bills/owner`, and `houseId` on owner tickets (`ListOwnerTicketsQueryDto` + `tenancy.room.houseId` filter, IDOR-safe, tested).
- [x] **[LOW]** ~~Per-payment receipt artifact~~ ✅ 2026-07-11: `GET /payments/:id/receipt.pdf` — owner/tenant/admin scoped (tenant access is a new, separate service path; `detail()` untouched), ACCEPTED-only (else 409), deliberately NOT tier-gated (the free-tier counterpart to the PRO SOA); pdfmake renderer `payments/receipt-pdf.ts` mirroring `soa-pdf.ts`, deposit-settlement sentinel labeled honestly. App: "Share receipt" on the owner review screen + tenant bill payment rows via the existing `shareBytes` helper.
- [x] **[LOW]** Invite-code lifecycle — ◐ mostly done 2026-07-10: owner `GET /tenancies/invites?status=&houseId=` + `DELETE /tenancies/invites/:inviteId` (used → 409, race-safe); admin `GET /admin/invite-codes?code=` + `POST /admin/invite-codes/:id/void` (audited); cleanup via the new maintenance cron; TTL configurable via `INVITE_CODE_TTL_HOURS` (validated at boot, default 168 h, in `.env.example`). ✅ complete 2026-07-10.
- [x] **[LOW]** ~~`RoomItem.photoPath` is dead schema~~ ✅ 2026-07-10: verified unused end-to-end and dropped (migration `20260710020000_drop_room_item_photo_path`).
- [x] **[LOW]** ~~Per-device logout~~ ✅ 2026-07-10: optional `refreshToken` in the logout body revokes just that session (hashed lookup); no body keeps revoke-all — backward compatible.

### Improve — quality / perf / ops

- [x] **[MED]** ~~No graceful shutdown~~ ✅ 2026-07-06: `app.enableShutdownHooks()` wired; Prisma disconnect confirmed.
- [x] **[MED]** ~~Reminder cron dedup~~ ✅ 2026-07-10: `ReminderLog` table with unique `(billId, type)` (migration `20260710010000` incl. backfill from existing reminder notifications — no post-deploy re-sends); insert-first with P2002 tolerance replaces the JSON-path `findFirst`.
- [x] **[MED]** ~~Cron single-instance constraint comment-only~~ ✅ 2026-07-10: `common/cron-lock.ts` — `withCronLock()` wraps every cron in `pg_try_advisory_xact_lock` (skip-not-block, auto-release); applied to rent-bills, due-date-reminders, and the new maintenance cron.
- [x] **[LOW]** ~~Retention jobs for unbounded tables~~ ✅ 2026-07-10: daily 04:00 Manila maintenance cron (lock-wrapped) deletes expired RefreshTokens, used/expired InviteCodes past 30 d grace, read Notifications >90 d, DeviceTokens stale >180 d; counts logged. `backend/src/maintenance/`
- [x] **[LOW]** ~~Missing FK indexes~~ ✅ 2026-07-06: `InviteCode.tenancyId` + `TicketPhoto.ticketId` indexed (migration `20260705020000`, apply with `migrate deploy`).
- [x] **[LOW]** ~~Whole-table in-memory aggregation~~ ✅ 2026-07-10: dashboard summary now uses `$queryRaw` GROUP BY (revenue series, outstanding/overdue mirroring `bill-status.ts`) + Prisma aggregates, all in `Promise.all`; admin owner-detail payments use `groupBy`. Shapes + Manila semantics unchanged (tests updated/added). Bills/payments *list* endpoints intentionally left — they return full rows, not aggregations.
- [x] **[LOW]** ~~Prisma race errors → generic 500s~~ ✅ 2026-07-06: escaped P2002 → 409, P2025 → 404 in the exception filter (envelope unchanged).
- [x] **[LOW]** ~~Enable TS strict flags~~ ✅ 2026-07-11: full `strict: true` + `noFallthroughCasesInSwitch` — the codebase was already nearly strict (the note was a stale config, not stale code); fallout was 65 DTO definite-assignment markers + 1 spec cast, zero money-path findings, no behavior change. `tsc --noEmit` covers specs/seed/scripts.
- [x] **[LOW]** Coverage gates + smoke scripts — ◐ 2026-07-10: floors ratcheted 41–46% → **57–61%** (actual ~60–64%); `smoke-billing.mjs` retired (duplicated the payments e2e), the other three wired as `npm run smoke:admin|smoke:notifications|smoke:tickets` + README line. Still open: e2e for auth refresh races, `/files` ACL matrix, ordering lifecycle, admin endpoints (needs a live DB). `backend/package.json`
- [x] **[LOW]** ~~API versioning (`/v1`)~~ ✅ 2026-07-11: clean cutover (all consumers ship from this repo) — `setGlobalPrefix('v1', { exclude: ['health'] })`; `/health` stays bare for compose/Caddy checks, Swagger UI stays at `/docs` (document paths show `/v1`); e2e bootstraps share `test/helpers/prefix.ts` so main/test can't drift; smoke scripts, app Dio baseUrl (`API_BASE_URL` stays host-only — the `/v1` lives in `api_client.dart`), admin BFF `apiUrl()` helper in `lib/api.ts` (+ its vitest URL assertions), web waitlist forward, and DEPLOY.md curls all updated. `main.ts`
- [x] **[LOW]** ~~Notification fan-out is fire-and-forget~~ ✅ 2026-07-10: `sendWithRetry` — 3 attempts with 1 s/5 s backoff per channel, still non-blocking, final failure logged, config-absence never retried; tested. (Queue/broker stays Phase 4.) `notifications/notification-delivery.service.ts`
- [x] **[LOW]** ~~Compose logging has no rotation~~ ✅ 2026-07-06: json-file 10m×3 on db/api/caddy. ◐ WAL archiving (24 h RPO) remains a future call when money volume justifies.

---

## 2) Flutter app

### Fix — bugs & correctness

- [x] **[HIGH]** ~~`state.extra` casts crash on cold deep links~~ ✅ 2026-07-05: orders/profile-edit/identity resolve by id when `extra` is null (payment review already had a fallback); fast path kept.
- [x] **[MED]** ~~`refreshDioProvider` has no timeouts~~ ✅ 2026-07-05: main Dio's connect/receive timeouts applied.
- [x] **[MED]** ~~Payment decision invalidation gap~~ ✅ 2026-07-05: accept/reject also invalidates bill detail, tenancy/owner bills, dashboard.
- [x] **[MED]** ~~Order + move-out invalidation gaps~~ ✅ 2026-07-05: order actions invalidate bill/dashboard providers; move-out/archive invalidates dashboard + subscription.
- [x] **[MED]** ~~Failed `loadMore` wipes the tab~~ ✅ 2026-07-05: `skipError: true`, items retained, tail retry — plus a second real bug fixed (riverpod state merge kept `loadingMore` stuck true).
- [x] **[MED]** ~~`ImagePicker` un-caught ×4~~ ✅ 2026-07-05: shared `pickImageSafely` with permission-aware messages at all call sites.
- [x] **[MED]** ~~Deposit/advance can't be cleared~~ ✅ 2026-07-05: emptied fields send explicit `0` when a value existed; "Leave 0 if none" helper text.
- [x] **[LOW]** ~~`receiveTimeout`/`sendTimeout` generic message~~ ✅ 2026-07-05: mapped to the connection hint.
- [x] **[LOW]** ~~Amount validators reject commas~~ ✅ 2026-07-05: centralized comma/space-tolerant parsing in `core/utils/validators.dart`.
- [x] **[LOW]** ~~No overpay warning~~ ✅ 2026-07-05: non-blocking inline warning when the amount exceeds `bill.remaining`.
- [x] **[LOW]** ~~Ticket thread never refreshes~~ ✅ 2026-07-05: pull-to-refresh on the thread.
- [x] **[LOW]** ~~Register error parity~~ ✅ 2026-07-05: shared `ErrorBanner` + warning haptic, matching login.
- [x] **[LOW]** ~~Dead cart plumbing~~ ✅ 2026-07-05: `CartState.note`/`setNote` removed.

### Add — missing features

- [x] **[HIGH]** ~~House editing unreachable~~ ✅ 2026-07-05: HouseDetail shows name/address + Edit action pushing `house/:id/edit`. ✅ House archive shipped end-to-end 2026-07-10: backend `POST /houses/:id/archive` (`BoardingHouse.archivedAt`, migration `20260710030000`; 409 when occupied or already archived, occupant re-check in-transaction, `ARCHIVE_HOUSE` audited; archived houses excluded from vacancies, flagged in lists, 409 on new rooms/tenants/invites) + app confirm-gated "Archive house" action, "Archived" badge, hidden edit/ordering on archived houses, provider invalidation.
- [ ] **[HIGH]** Onboarding (coach marks + FAQ) — designed in the onboarding plan, nothing built; no first-run guidance or help surface at all. *(Deliberately deferred — its own build phase.)*
- [ ] **[MED]** FCM push integration — backend delivery layer already exists (firebase-admin, device-token registry, email fallback, env-gated); the app never registers tokens. Add `firebase_messaging`, permission prompt, token registration, and tap→deep-link handling (the `state.extra` fixes are now in). In-app 60 s poll remains the stopgap. *(Deferred — needs a Firebase project.)*
- [x] **[MED]** ~~Search/filter/sort~~ ✅ 2026-07-10: client-side search now also on owner tickets (title/tenant, composes with the Active/Resolved segment), notifications (title/body), and pending payments (tenant/amount, comma- and ₱-tolerant); "no matches" empty state distinguished from true empties. Payment history stays server-paginated (no search by design).
- [x] **[MED]** ~~Pagination for `myBills`, `ownerBills`, both ticket lists, notifications~~ ✅ 2026-07-11: payment-history cursor implementation copied (shared `CursorPage` model + `LoadMoreFooter` widget, scroll-to-end prefetch, failed loadMore keeps items + tail retry, provider names kept so all invalidation call sites still work); refresh/RefreshableEmpty/client-search/badge behavior preserved. ⚠️ The changed `.g.dart` files are hand-written (riverpod codegen still broken on this toolchain) — regenerate with the Riverpod 3 migration.
- [x] **[MED]** ~~Empty states aren't scrollable~~ ✅ 2026-07-06: shared `RefreshableEmpty` applied to 14 screens (incl. arrears + owner bills, beyond the original list).
- [x] **[MED]** Localization groundwork — ◐ groundwork ✅ 2026-07-11: `flutter_localizations` + `l10n.yaml` (tracked gen-l10n output in `lib/l10n/gen` — no build_runner), `context.l10n` extension, **139 ARB keys** incl. ICU plurals replacing hand-rolled ones; fully migrated: core widgets, validators, formats, nav/shell labels, auth (reference pattern), profile, notifications. Still hardcoded English: bills, payments, rooms, tickets, dashboard, ordering, statements, reports, subscription, settings — migrate feature-by-feature; Filipino pass = add `app_fil.arb` + locale picker + server-error mapping.
- [x] **[LOW]** ~~Profile screen gaps~~ ✅ 2026-07-06: About (name+version), Help & support (mailto), Terms + Privacy links added. ✅ **Account deletion shipped 2026-07-11** (Google Play requirement): password-confirmed `DELETE /auth/account` (403 admin, 409 tenant-with-ACTIVE-tenancy / owner-with-non-archived-tenancies), one transaction anonymizes PII + tombstones the email (re-registerable) + revokes all sessions/devices/codes, ledger preserved per privacy policy, `DELETE_ACCOUNT` audited; app danger row → consequences screen with type-DELETE-to-confirm, local purge like logout.
- [x] **[LOW]** ~~App-update prompt / minimum-version gate~~ ✅ 2026-07-11: app side built against the existing `GET /meta/app-version` (`APP_MIN_BUILD`/`APP_LATEST_BUILD`/`APP_DOWNLOAD_URL`, now in `.env.example`): startup fetch (failure-silent), below minBuild → blocking Update-required screen, below latestBuild → one-time-per-version banner (SharedPreferences-cached); pure `decideUpdateGate()` unit-tested ×15.
- [x] **[LOW]** ~~Portrait lock~~ ✅ 2026-07-05: `SystemChrome` lock + iPhone plist orientations reduced (iPad untouched).

### Improve — UX & polish

- [x] **[MED]** ~~Brand hygiene~~ ✅ 2026-07-05: `title: 'StayNa'`, real pubspec description (package name intentionally unchanged).
- [x] **[MED]** ~~Unbranded splash flash~~ ✅ 2026-07-06: `flutter_native_splash` — light/dark backgrounds + centered logo, Android 12 section, iOS LaunchImage.
- [x] **[MED]** ~~Error-surface inconsistency~~ ✅ 2026-07-06: 11 form screens migrated to the shared `ErrorBanner`; the arrears raw-`$e` leak now uses `apiErrorMessage`.
- [x] **[MED]** ~~Notification dismiss unconfirmed~~ ✅ 2026-07-06: standard destructive confirm dialog (Cancel / danger Dismiss + haptic) before the DELETE.
- [x] **[LOW]** ~~Revenue chart is decoration~~ ✅ 2026-07-06: touch tooltips (month + ₱) and a compact labeled y-axis ("₱10k" style).
- [x] **[LOW]** ~~Ad-hoc `TextStyle`s~~ ✅ 2026-07-06: arrears/orders/catalog (+ tenant orders) moved to theme styles + tokens.
- [x] **[LOW]** ~~Silent success on move-out/archive/remove-guest~~ ✅ 2026-07-06: success snackbars added (archive's messenger captured pre-pop).
- [x] **[LOW]** ~~Blocking logout~~ ✅ 2026-07-06: session cleared instantly; server logout fires best-effort in the background; purge behavior kept.
- [x] **[LOW]** ~~`formatPeso` "₱1,500.5"~~ ✅ 2026-07-06: always 0 or exactly 2 decimals; format test suite added.
- [x] **[LOW]** ~~Submit-only validation~~ ✅ 2026-07-06: `AutovalidateMode.onUserInteraction` on all 15 forms (focus-first-invalid not built — acceptable trade).
- [x] **[LOW]** ~~Full-res decode into tiles~~ ✅ 2026-07-06: `AuthImage` gained `cacheWidth`/`cacheHeight`, set at 8 thumbnail sites; viewer unbounded.
- [x] **[LOW]** ~~Alerts badge string match~~ ✅ 2026-07-05: structural `ShellTab.showsUnreadBadge` flag.
- [x] **[LOW]** ~~No GoRouter `errorBuilder`~~ ✅ 2026-07-05: branded unknown-route screen with role-aware "Go home".

### Code quality & release readiness

- [ ] **[MED]** Launcher icon master is visibly upscaled (soft edges at 1024 px) — regenerate from a clean vector before store submission, *after* the blue-vs-teal decision (icon, `colors.xml`, launcher config all bake in blue). `app/assets/logo/icon_master.png`
- [x] **[MED]** ~~`minSdk` implicit 21~~ ✅ 2026-07-05: pinned to 23 explicitly.
- [x] **[MED]** ~~Release silently targets the emulator URL~~ ✅ 2026-07-05: release builds fail fast with rebuild instructions when `API_BASE_URL` is the emulator default. ◐ Version still `1.0.0+1` and no dev/prod flavors — bump/flavor when cutting a release.
- [x] **[MED]** ~~riverpod_lint dormant~~ ✅ 2026-07-06: `custom_lint` plugin enabled in `analysis_options.yaml`. ⚠️ The CLI is currently inoperable on this toolchain (riverpod_lint 2.x analyzer cap vs Dart 3.12 AST in sentry_flutter) — zero findings ≠ clean; revisit with Riverpod 3.
- [ ] **[MED]** Test gaps — ◐ further improved 2026-07-10 (139 → **170 tests**): `BrandController` (6), lifecycle refresher (5), payment form validation incl. comma parsing + overpay warning (6), forced-change-password redirects (+3), auth repository flag parsing (+3), house-archive model/repo/widget flows (+8). Goldens still untested.
- [x] **[LOW]** ~~Dead code~~ ✅ 2026-07-06: `cached_network_image` dep removed, dead `ProfilesRepository.updateTenantProfile` deleted, `AppTheme.light()/dark()` replaced by test helpers.
- [x] **[LOW]** ~~`DashboardScreen` misplaced~~ ✅ 2026-07-06: moved to `features/dashboard/presentation/`.
- [x] **[LOW]** ~~Copy-pasted section widgets~~ ✅ 2026-07-06: `SectionHint`/`SectionError`/`DetailRow` extracted to `core/widgets/section_widgets.dart`; four screens deduped.
- [x] **[LOW]** ~~`findById` walks every page~~ ✅ 2026-07-06: uses the new `GET /payments/:id` first, page-walk only as a 404 fallback.

---

## 3) Admin web (Next.js)

### Fix — bugs & correctness

- [x] **[MED]** ~~Transient backend failure during refresh permanently kills the session~~ ✅ Fixed 2026-07-05 alongside the §0 refresh-race fix: `tryRefresh()` clears only on 401/403; 5xx/network keeps the cookies. `admin/lib/api.ts`
- [x] **[MED]** ~~`tierPaidThru` ISO vs date-input~~ ✅ 2026-07-05: normalized to `YYYY-MM-DD` at one fetch boundary (`normalizeOwner`); detail header uses `formatDate`; types comment fixed.
- [x] **[MED]** ~~Filters/sort only refine the loaded page~~ ✅ 2026-07-05/06: UI sends `status`/`tier`/`sort`/`order` server-side (page resets on change; client refine removed) and the backend `listOwners` now supports them. "Houses" column is intentionally no longer sortable.
- [x] **[MED]** ~~Inconsistent 401 handling~~ ✅ 2026-07-05: shared `clientFetch` helper (JSON + error extraction + 401 → `/login`) adopted across all dialogs and hooks.
- [x] **[LOW]** ~~Stale tab "Unexpected token '<'"~~ ✅ 2026-07-05: `/api` and file-like paths excluded from the middleware matcher.
- [x] **[LOW]** ~~Malformed JSON crashes login route~~ ✅ 2026-07-05: guarded → 400.
- [x] **[LOW]** ~~StatCards eternal skeleton / errors as "0 pending"~~ ✅ 2026-07-05: explicit error cards with retry; upgrade-load errors distinguished from empty.
- [x] **[LOW]** ~~Local-timezone overdue~~ ✅ 2026-07-05: Manila calendar date (UTC+8, no DST).
- [x] **[LOW]** ~~"Activate" unconfirmed~~ ✅ 2026-07-05: same ConfirmDialog + in-flight guard as suspend/reset.

### Security

- [x] **[MED]** ~~Next.js 14.2.15 (CVE-2025-29927)~~ ✅ 2026-07-05: bumped to 14.2.35 (web too). Remaining advisories require Next 15/16 — future major bump.
- [x] **[MED]** ~~Logout leaves the server-side refresh token alive~~ ✅ 2026-07-05: refresh-then-logout when the access cookie lapsed; cookies always cleared.
- [x] **[MED]** ~~No `X-Forwarded-For`~~ ✅ 2026-07-05: forwarded on every proxied request — and the backend now throttles login per-email anyway (the real lockout fix).
- [x] **[LOW]** ~~CSRF only `sameSite=lax`~~ ✅ 2026-07-05: same-origin Origin check on all mutating BFF calls as a second layer.
- [x] **[LOW]** ~~No security headers~~ ✅ 2026-07-05: nosniff, Referrer-Policy, X-Frame-Options DENY + CSP `frame-ancestors 'none'`.
- [x] **[LOW]** ~~30-day rolling refresh for a super-admin console~~ ✅ 2026-07-10: 12 h absolute cap (login-stamped marker cookie, enforced in middleware + `apiFetch`; refresh cookie maxAge 12 h doubles as idle cap) + `__Host-` cookie prefix in production (dev stays unprefixed, same gate as `secure`). Deploy note: existing sessions log out once.

### Add — missing features

- [x] **[MED]** ~~No owner editing~~ ✅ 2026-07-05/06: `PATCH /admin/owners/:id` (phone-clearable, 409 on email conflict, audited) + "Edit details" dialog in the console.
- [x] **[MED]** ~~Audit log shows no actor~~ ✅ 2026-07-05/06: Who column (actor name/email, tolerant of nulls); `CREATE_OWNER` + `UPDATE_OWNER` actions recorded.
- [x] **[MED]** ~~Owner detail read-only~~ ✅ 2026-07-05: the row actions (reset/suspend/subscription + edit) are mounted on the detail header too.
- [x] **[MED]** Admin account self-service — ◐ 2026-07-10: change-password UI shipped (dialog in the shell, BFF re-sets cookies from the returned pair). ✅ complete 2026-07-11: admin management UI — backend `GET/POST /admin/admins` + `POST /admin/admins/:id/deactivate|activate|reset-password` (temp password + `mustChangePassword`, session revocation, self-target → 409 / wrong-role → 409 / missing → 404, all audited, `isSelf` computed per row) + console `/admins` page (nav item, create → CredentialDialog one-time password, confirm-gated row actions disabled on your own row). CLI `create-admin` remains the bootstrap path for the first admin.
- [x] **[LOW]** ~~Handled upgrade-requests history view~~ ✅ 2026-07-10: Pending/Handled segmented control, lazy-cached handled history, read-only "Handled" badge; panel stays visible when the queue is empty so the tab is reachable.
- [x] **[LOW]** ~~Platform-stats endpoint~~ ✅ 2026-07-10: `GET /admin/stats` (one `$transaction` of counts: owners/houses/tenants/activeTenancies/unpaidBills/overdueBills/pendingUpgradeRequests) + admin BFF proxy; dashboard KPIs use it with validated-shape fallback to the old computation. The "Overdue owners" card intentionally keeps `/api/owners/overdue` (stats counts tenant bills, not owners past paid-through).
- [x] **[LOW]** ~~Invite-code lookup/void for support~~ ✅ complete 2026-07-10: backend endpoints (`GET /admin/invite-codes?code=`, `POST /admin/invite-codes/:id/void`, audited; void = expire-now) + console UI (`/invites` page: search → status badge + tenancy/house/owner context, confirm-gated Void when ACTIVE, 404/409/empty states) + suspend-only lifecycle section in `admin/README.md`.

### Improve — UX / brand / quality

- [ ] **[MED]** Teal rebrand targets (once §0 decision lands): `--primary`/`--ring` in both `:root` and `.dark` of `admin/app/globals.css` (lines 17, 31, 42, 57), warm neutrals, `admin/public/stayna-logo.png`. Amend `design-system/MASTER.md` first (it still documents `#0095F6` as THE accent).
- [x] **[MED]** ~~No web font actually loads~~ ✅ 2026-07-10: Inter loaded via `next/font/google` and wired to `--font-inter`. (Plus Jakarta Sans swap stays gated on the §0 rebrand decision.)
- [x] **[MED]** ~~No favicon/app icon at all~~ ✅ 2026-07-10: `admin/app/icon.png` (64 px) + `apple-icon.png` (180 px) generated from the existing logo.
- [x] **[MED]** ~~No shared client fetch helper~~ ✅ 2026-07-05: `admin/lib/client-fetch.ts` unifies fetch/JSON/error extraction + 401 redirect across all dialogs and hooks.
- [x] **[LOW]** ~~Truncated audit ids~~ ✅ 2026-07-05: copy-full-id button (clipboard + toast, full id in title/aria).
- [x] **[LOW]** ~~Paid-thru + amber hardcode~~ ✅ 2026-07-05: `formatDate` everywhere; `--warning` token added per MASTER.md and used.
- [x] **[LOW]** ~~Rows not clickable~~ ✅ 2026-07-05: full-row navigation with propagation-stopped action cells.
- [x] **[LOW]** ~~Stale README~~ ✅ 2026-07-05: documents the drill-down/SOA reality and all routes.
- [x] **[LOW]** ~~Zero tests~~ ✅ 2026-07-10: vitest wired (`npm test`, node env, `.mts` config for Node 20); **21 tests** — `apiFetch`/`tryRefresh` (401→refresh→retry, 401/403 clears vs 5xx/network keeps cookies, 12 h cap, origin check) + login route role-gate (non-ADMIN → 403 no cookies, malformed JSON → 400, ADMIN → cookies). No production code changed.
- [x] **[LOW]** ~~`API_BASE_URL` silent localhost fallback + brittle matcher~~ ✅ 2026-07-05: hard-fails at first use in production (build phase exempt); matcher now pattern-based.

---

## 4) Landing page (web/)

### Fix

- [x] **[MED]** ~~Stale pricing bullet~~ ✅ 2026-07-05: Pro bullets now advertise the live arrears report/export + catalog ordering.
- [x] **[MED]** ~~"Nothing to install" FAQ~~ ✅ 2026-07-05: honest sideload wording (we set up the account and send the app).
- [x] **[MED]** ~~WCAG AA contrast failures~~ ✅ 2026-07-05: token-level fix — meaningful copy uses `ink-soft` #737373 (4.54:1), links/filled buttons use `clay-press` #1774C6 (4.63:1) with `clay-deep` hover; `ink-faint` demoted to decoration-only. (Teal text-shade note stands for the future rebrand.)
- [x] **[MED]** ~~Stray brand hexes~~ ✅ 2026-07-05: centralized in `web/lib/brand.ts` → Tailwind config, OG image, and CSS vars for focus/selection (same values).
- [x] **[LOW]** ~~Dead `TicketThread` / `Reveal.id`~~ ✅ 2026-07-05: TicketThread wired into a new "Maintenance tickets" FeatureRow; unused `id` prop dropped.
- [x] **[LOW]** ~~"© 2026" hardcoded~~ ✅ 2026-07-05: dynamic year.
- [x] **[LOW]** ~~Next 14.2.15 + lint skipped in builds~~ ✅ 2026-07-05: 14.2.35; `ignoreDuringBuilds` removed (builds lint again).

### Add — missing pages & features

- [x] **[HIGH]** ~~No robots/sitemap~~ ✅ 2026-07-05: `robots.ts` (disallows `/api/`) + `sitemap.ts` (`/`, `/download`, `/privacy`, `/terms`), base URL env-overridable.
- [x] **[MED]** ~~Zero analytics~~ ✅ 2026-07-05: `@vercel/analytics` in the root layout (cookie-free; disclosed in the privacy policy). **Operator: enable Web Analytics in the Vercel dashboard.**
- [x] **[MED]** ~~No JSON-LD~~ ✅ 2026-07-05: one `@graph` with Organization, SoftwareApplication (real ₱ tiers), FAQPage built from the exported FAQ data (can't drift from visible copy).
- [x] **[MED]** ~~Default 404~~ ✅ 2026-07-05: branded `not-found.tsx` ("Walang ganyang kwarto dito."), returns 404.
- [x] **[MED]** ~~No download page~~ ✅ 2026-07-05: `/download` with sideload steps + request-the-app CTA (APK link slot marked for later), footer-linked.
- [x] **[MED]** ~~Waitlist honeypot-only~~ ✅ 2026-07-05: per-IP sliding-window rate limit (per-instance limitation documented) + field length caps before any forwarding; friendly 429 surfaced client-side.
- [ ] **[MED]** Social proof once real owner quotes exist (TrustStrip is a claim, not proof) — don't fabricate. `TrustStrip.tsx`
- [x] **[LOW]** ~~Metadata gaps~~ ✅ 2026-07-05: apple-icon, web manifest, themeColor/viewport, skip-to-content link. ◐ Changelog page not built (defer until owners are onboarded).

### Improve — brand / content / SEO

- [ ] **[HIGH]** Landing rebrand execution (post-§0): swap the `clay` token set in `web/tailwind.config.ts:14-31`, warm the neutrals, regenerate `icon.png` from the new logo. Good news: all five phone mockups are token-driven JSX (no PNG screenshots) — they flip automatically.
- [ ] **[MED]** Typography decision: landing uses Fraunces + Inter while the brand font is (to become) Plus Jakarta Sans — adopt Jakarta for `font-sans` or accept a marketing-only serif. Either way, mockup phone screens should render sans (the real app never shows a serif). `web/app/layout.tsx:7-17`, `mockups/*`
- [x] **[MED]** ~~Shipped features not advertised~~ ✅ 2026-07-05: new cards for catalog ordering (Pro), arrears report (Pro), owner branding presets, plus the tickets FeatureRow.
- [ ] **[MED]** PH-market contact channel: only `mailto:hello@stayna.app` — add Messenger/Viber (needs real accounts), and confirm that mailbox actually exists before launch. `Footer.tsx`
- [x] **[LOW]** ~~RA 10173 framing~~ ✅ 2026-07-05: the rewritten privacy policy carries DPA rights + NPC complaint path.
- [x] **[LOW]** ~~`Reveal` animates on mount~~ ✅ 2026-07-05: in-view animation with a hydration gate so SSR HTML never hides content. ◐ framer-motion kept (dropping it for CSS/IO remains optional).
- [x] **[LOW]** ~~85 KB PNG favicon + Georgia OG font~~ ✅ 2026-07-10: `icon.png` resized to 48 px / 2 KB (artwork untouched); OG image renders Fraunces 700 + Inter 400 from vendored latin TTFs (runtime-verified); manifest sizes corrected; JSON-LD logo repointed to the full-res apple-icon (schema.org minimum).
- [x] **[LOW]** ~~Plain `<a>` legal links + unlocked mobile menu~~ ✅ 2026-07-05: `next/link` everywhere; menu locks body scroll and closes on navigation.

---

## 5) Cross-cutting & process

- [x] **[MED]** ~~CI advisory~~ ✅ 2026-07-05: `continue-on-error` removed on all four surface jobs — red now fails the check set. **Operator: add the checks to `main` branch protection on GitHub.**
- [x] **[MED]** Doc reconciliation — ◐ 2026-07-10: `web/README.md` rewritten with every claim verified against code (routes, waitlist pipeline order, env vars, JSON-LD, analytics). ✅ complete 2026-07-11: the pre-06-15 spec docs (`ASSESSMENT.md`, `PHASE1–3.md`) already carry dated "Historical document — superseded" banners (landed in `2ec8e0a`, verified via git blame); root `README.md` structure section fixed (admin/ + web/ surfaces were missing); URL examples updated for `/v1`.
- [ ] **[LOW]** Automated Play internal-track builds (versioned, signed) — signing config now exists; needs the keystore + a CI job.
- [ ] **[LOW]** Memory/runbook hygiene: `DR-RUNBOOK.md` restore drill should be exercised on a schedule (backup automation itself is done).

---

## 6) Roadmap items still open (deliberate deferrals — from PHASE3.md / ASSESSMENT.md)

**Phase 3 remainder**
- [ ] Reporting 3.2 later increments: standalone revenue report + export, occupancy/revenue trends over time, per-house P&L (requires an expense model first), tenant-facing summaries, scheduled/emailed exports, XLSX, date-range/per-house export filters.
- [ ] Ordering fast-follows: recurring add-ons (monthly wifi — mirrors the rent cron), stock/inventory counts, refunds, delivery time-slots, discounts/promotions, admin-web ordering visibility.
- [ ] 3.4 KYC / ID-document capture (not yet specced).
- [ ] Over-cap extras: auto-lock on downgrade, bulk "lock all over-cap", admin-side lock management. — ◐ 2026-07-11: **auto-lock on downgrade shipped** (`SubscriptionService.autoLockOverCap` — vacant-only, newest-first, occupied entities never locked; runs on admin `setSubscription` downgrades with the lock summary in the `SET_TIER` audit, and in the cancel-subscription auto-downgrade cron). Bulk "lock all over-cap" and admin-side lock management still open.

**Phase 4 (demand-driven — keep last)**
- [ ] HA: managed Postgres, externalize in-process crons (queue/scheduler) so the API can run >1 instance.
- [ ] Self-serve owner signup + payment gateway (GCash/card) + subscription automation (proration, dunning, receipts).
- [ ] i18n (English + Filipino) building on the string-centralization item in §2.
- [ ] Web owner portal / public API / tenant self-declared guests.

---

## 7) Feature requests — 2026-07-10 (owner input, not yet triaged/specced)

### Subscription & monetization

- [x] **Downgrade plan option** — ✅ 2026-07-11: `POST /subscription/downgrade-request` (strictly-lower tier else 409; same one-open-request-per-owner reuse semantics as upgrades; typed `DOWNGRADE_REQUESTED` admin notification) flowing through the existing admin queue, retitled "Plan change requests" with a Downgrade badge. The §6 over-cap auto-lock landed with it: admin `setSubscription` now auto-locks vacant over-cap houses/rooms on any tier downgrade (summary audited + returned). App: "Manage plan" sheet on the dashboard plan card + `/o/dashboard/downgrade` screen mirroring the upgrade screen.
- [x] **Unsubscribe option** — ✅ 2026-07-11: `POST /subscription/cancel` / `resume` (`User.subscriptionCancelledAt`, migration `20260711130000`; FREE tier → 409; audited `CANCEL_SUBSCRIPTION`/`RESUME_SUBSCRIPTION`; admins notified `SUBSCRIPTION_CANCELLED`); the daily maintenance cron auto-downgrades cancelled owners whose `tierPaidThru` has lapsed (or is null → next run): tier → FREE in-transaction + `autoLockOverCap` + `AUTO_DOWNGRADE` audit + `SUBSCRIPTION_ENDED` owner notification. `GET /subscription` carries `cancelAtPeriodEnd`/`cancelsAt`. App: cancel confirm spells out Free caps + that vacant over-cap rooms/houses get locked; plan card shows "Cancels on ‹date›" + Resume.
- [x] **Free-tier upgrade redirect** — ✅ 2026-07-11: on FREE tier the upsell button is now "See plans & pricing" and opens `https://stayna.app/#pricing` in the external browser (url_launcher, profile-screen `_openExternal` pattern); no in-app upgrade request is raised from FREE. Paid tiers keep the in-app request flow (upgrade STANDARD→PRO stays off the payment path anyway).
- [x] **Play Store support + payment template** — ✅ 2026-07-11: `docs/PLAY-STORE.md` (every claim verified against source): current sideload distribution + internal-track prerequisites (keystore, CI), data-safety mapping for the account-deletion flow, support surfaces (in-app Help & support mailto + website footer — mailbox confirmation still flagged), off-app payments compliance rationale (real-world service, no IAP steering; FREE-tier website redirect + request-based paid flows), and a 5-step operator payment runbook with a GCash/bank message template; ends with the operator TODO checklist.

### Billing & payments

- [x] **Owner-configured utility bills** — ✅ 2026-07-11 via the §1 recurring-billing item: `BillTemplate` CRUD + monthly cron (fixed-amount templates, house-wide or per-tenancy). Meter readings and an owner-app management UI for templates are still open (backend-only so far — endpoints exist, no app screen).
- [x] **Payment terms between tenant and owner** — ✅ 2026-07-11: `Tenancy.graceDays` (0–30, default 0) + `acceptedMethods`/`lateRules` free text (migration `20260711140000`; dueDay already existed). OVERDUE is now uniformly `dueDate + graceDays < Manila today` — `withDerivedStatus` gained an optional graceDays param swept through bills list/detail/myBills/createExtra, payment submit, arrears report, dashboard SQL, and the admin `getStats` SQL (converted from Prisma count to a grace-aware raw count); overdue reminders wait out grace while due-soon/due-today stay on the true due date (in-grace bills fire nothing). Owner: terms fields on the tenancy form + terms card on tenant detail; tenant: grace/methods/rules rows in My Room. Bill generation and stored dueDates unchanged — grace shifts classification only.

### Tenancy operations

- [x] **Tenant room transfer** — ✅ 2026-07-11 (wave 6, uncommitted; verified `nest build` + jest 633/633, app analyze clean + 211 tests): `POST /tenancies/:id/transfer` (owner-only, IDOR-safe) + `RoomTransfer` history table (migration `20260711100000`). Ledger treatment in one serializable tx: current-period unpaid RENT bill voided → close-out prorated bill (old room, period-start→day-before-effective at old rent) + prorated bill (new room, effective→period-end at new rent); if the bill already has accepted money it's untouched and a rent *increase* issues a prorated EXTRA adjustment (decrease just noted). Single replacement carries the period key so the rent cron's waive-semantics pre-check can't resurrect/duplicate; transfers capped ≤1 period ahead; `TRANSFER_TENANCY` audit + tenant notification. App: "Transfer room" in the room-detail tenancy sheet → picker (full rooms disabled) + date + rent + proration-spelling-out confirm dialog. `tenancies/*`, `app/lib/features/rooms/presentation/transfer_room_screen.dart`
- [x] **House rules & policies** — ✅ 2026-07-11 (wave 6, uncommitted; verified as above): `HouseRule` + one-per-tenancy `HouseRuleAcknowledgement` (migration `20260711110000`). Owner CRUD + reorder under `/houses/:houseId/rules` (audited, archived-house 409, modeled on bill-templates); tenant read + idempotent acknowledge under `/tenancies/me/house-rules` (first ack notifies owner via typed `HOUSE_RULES_ACKNOWLEDGED`). App: owner management screen (drag-reorder via `onReorderItem`, add/edit sheet, confirm-gated delete, read-only when archived) off house detail; tenant view + "Acknowledge" off My Room → Policies. `house-rules/*`, `app/lib/features/house_rules/`
- [x] **Visitor pass** — ✅ 2026-07-11 (wave 6, uncommitted; verified as above): `VisitorPass` (PENDING/APPROVED/DENIED/CANCELLED, migration `20260711120000`). Tenant `POST /visitor-passes` (ACTIVE-tenancy-scoped, strict-date, ≤30 days) + `/me` (cursor-paginated) + `/:id/cancel`; owner `/owner?status=&houseId=` (cursor-paginated, IDOR-safe context) + `/:id/approve` / `/:id/deny` using the race-safe conditional PENDING→409 pattern from payments; notifications both ways. App: tenant request/list/cancel off My Room → Policies; owner queue off the Tickets AppBar badge with Pending/Decided toggle + deny-with-note. `visitor-passes/*`, `app/lib/features/visitor_passes/`

### UI / branding

- [x] **Buttons must look clickable** — ✅ 2026-07-11 (wave 6, uncommitted; verified analyze clean + 211 tests). Centralized in `app_theme.dart`, **accent-color-agnostic** (keys off `ColorScheme`, so blue-now/teal-later/every per-owner palette + dark mode all work — §0 decision untouched): solid Filled≡Elevated primaries with real pressed/overlay feedback + ≥48dp targets, 1.5px-bordered Outlined secondaries, Text reserved for tertiary, `AppButtonStyles.dangerFilled/dangerText` for destructive, plus SegmentedButton/FAB/IconButton themes. Screen sweep pushed primary actions to Filled/Elevated (login, profile logout, splash, empty/error retry buttons). `app/lib/core/theme/app_theme.dart`
- [x] **Design system / branding — the app is too plain** — ✅ 2026-07-11 (wave 6, uncommitted; verified as above), **accent-agnostic** (the §0 teal-vs-blue decision still stands — nothing here bakes in a hue): token system `core/theme/app_spacing.dart` (`Insets`/`Gaps`/`AppRadius`/`IconSizes` on the 4/8 grid); deliberate `TextTheme` scale (added the missing `titleSmall` the dashboard silently fell back on, intentional line-heights/letter-spacing); component themes (cards, inputs, chips, dialogs, list tiles, tabs, dividers); four CustomPainter empty-state illustrations (`empty box`/`all caught up`/`disconnected`/`search no results`, no assets/packages) wired as defaults into `EmptyStateView`/`ErrorRetryView` so ~21 existing empty/error sites get art for free; iconography left Material-outlined per MASTER.md. **Follow-up:** amend `design-system/MASTER.md` to document the tokens/button hierarchy/illustration set. `app/lib/core/theme/`, `app/lib/core/widgets/app_illustrations.dart`

---

## Appendix — verified solid (don't re-fix)

- **Backend:** rotated SHA-256-hashed single-use refresh tokens; suspend kills sessions; no IDOR found across all modules checked; strict file-serving ACL + traversal guards + size caps; global ValidationPipe; Decimal money end-to-end; Manila-timezone handling correct; cron idempotency (void interaction aside); nightly pg_dump→S3 with restore script + systemd timer + DR runbook; request-id correlation + structured JSON logs; Sentry/FCM/SMTP/S3 cleanly env-gated.
- **App:** single-flight token refresh (11 tests); near-universal loading/error/empty states; flawless controller disposal; confirm-gated money actions; model cursor pagination in payment history; a11y baseline (semantics, tooltips, reduced-motion, text-scale clamp, ≥48 dp); complete dark mode incl. per-owner brand palettes; client-side image compression; auth-fetched private images purged on sign-out.
- **Admin:** httpOnly/secure/lax cookie BFF with tokens never in client JS; middleware covers every page with real authz server-side; skeleton/empty/error states on all lists; double-submit guards; credential dialog can't be accidentally dismissed; full dark mode; the asked-about features (search, pagination, owner drill-down, audit-log UI, SOA viewer, upgrade queue) already exist.
- **Web:** waitlist pipeline (validation, honeypot, backend persistence + webhook/Resend); pricing/limits verified exact against `tier-config.ts`; PH-market fit (₱, GCash framing, `en_PH`); no raster screenshots (token-driven JSX mockups); self-hosted fonts; metadata/OG baseline.
