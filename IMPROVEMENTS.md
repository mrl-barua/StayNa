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

- [ ] **[MED]** Move-out leaves ghost bills: rent cron ignores `moveOut` (bills generate 7 days ahead), and `archive()` neither voids future-period bills nor blocks regeneration — moved-out tenants keep seeing new bills. `bills/rent-bills.cron.ts:76-96`, `tenancies/tenancies.service.ts:181-199`
- [ ] **[MED]** Occupancy semantics disagree: capacity *enforcement* counts tenancies + active guests, but every *read* (rooms list/detail, houses, vacancies) counts only tenancies — UI can show a free slot that create-tenancy then rejects. `common/room-occupancy.ts` vs `rooms/rooms.service.ts:55-101`
- [ ] **[MED]** Payment accept/reject is check-then-write with no guard or transaction — concurrent accept+reject both succeed (last write wins), both notify. Use conditional `updateMany({ id, status: PENDING })` → 409 on count 0. `payments/payments.service.ts:130-185`
- [ ] **[MED]** Capacity check races: two concurrent tenancy/guest creates can both read `occupants < capacity` and overbook (default-isolation transaction). `tenancies/tenancies.service.ts:42-71`, `guests/guests.service.ts:73-89`
- [ ] **[MED]** Invite-registration race: `usedAt` checked outside the transaction, `inviteCode.update` unconditional — two concurrent registrations with one code both succeed and the second silently steals `tenancy.userId`; email-exists race surfaces as 500 not 409. `auth/auth.service.ts:31-88`
- [ ] **[MED]** `PATCH /rooms/:id` allows lowering `capacity` below current occupancy. `rooms/rooms.service.ts:103-132`
- [ ] **[LOW]** Arrears report shows `tenantName: null` for never-registered tenants — no fallback to `tenancy.tenantName`. `reports/reports.service.ts:90,126-128`
- [ ] **[LOW]** `GET /bills/owner` excludes ARCHIVED tenancies, so moved-out debtors vanish from the owner-wide list; the compensating arrears report is PRO-gated — FREE/STANDARD owners are blind to move-out arrears. `bills/bills.service.ts:81-107`
- [ ] **[LOW]** Owner-cancel of a CONFIRMED order runs `voidBill` and `order.update` in separate transactions — a failure in between leaves a voided bill on a still-CONFIRMED order. `ordering/orders.service.ts:205-243`
- [ ] **[LOW]** Upload orphans: blobs written before DB rows; failed creates strand files, avatar replacement never deletes the old one, hard-deletes keep photos forever. No GC job. `payments/payments.service.ts:77`, `profiles/profiles.service.ts:42-45`
- [ ] **[LOW]** Admins can't read notifications the system sends them (`NotificationsController` is `@Roles(OWNER, TENANT)`), and `requestUpgrade` writes raw `'UPGRADE_REQUESTED'` strings via `createMany`, bypassing the typed map and push/email delivery. `notifications/notifications.controller.ts:23`, `subscription/subscription.service.ts:338-353`
- [ ] **[LOW]** `voidBill` pre-checks `voidedAt` outside its transaction — concurrent voids duplicate auto-reject notifications. `bills/bills.service.ts:143-188`
- [x] **[LOW]** ~~`refresh()` delete-then-issue is non-atomic; concurrent reuse 500s (P2025)~~ ✅ Largely superseded 2026-07-05 by the grace-window rework: first use is transactional, in-grace concurrent reuse now succeeds by design. (Only an exotic past-grace concurrent-delete P2025 edge remains.) `auth/auth.service.ts`
- [ ] **[LOW]** `CreateExtraBillDto.dueDate` accepts offset datetimes (`@IsDateString`) — `2026-07-06T02:00+08:00` stores July 5. Require plain `YYYY-MM-DD`. `bills/dto/bills.dto.ts:24-26`

### Security

- [ ] **[MED]** No helmet/security headers on API or Caddy (no `nosniff`, HSTS…). Compounding: uploads validated only by client-declared Content-Type (no magic-byte sniff) and served `inline` — polyglot-image XSS is plausible in browser contexts. `main.ts`, `Caddyfile`, `uploads/uploads.service.ts:42-52`
- [ ] **[MED]** Suspension doesn't touch live access tokens — `JwtAuthGuard` never checks `active`, so a deactivated user keeps full API access up to 15 min. `common/guards/jwt-auth.guard.ts:34-42`
- [ ] **[MED]** No config validation at boot — a placeholder `JWT_ACCESS_SECRET` (`"change-me-access"` in `.env.example`) boots cleanly; `JWT_REFRESH_SECRET` is documented/required by compose but never read by code (dead config that misleads operators). `app.module.ts:32`
- [ ] **[MED]** Swagger `/docs` is publicly enabled on the documented PM2 deploy path (Option B's `.env` template omits `NODE_ENV`). `main.ts:48-62`, `DEPLOY.md` §4/§7
- [ ] **[MED]** Rate limiting is IP-keyed only (no per-account lockout/backoff) — weak under PH carrier CGNAT (one IP = many users; legit 429 storms, distributed attackers barely slowed). `auth/auth.controller.ts:16-38`
- [ ] **[LOW]** Government ID numbers + permanent addresses stored plaintext and readable by any owner the user *ever* rented from (per-tenancy scoping, not current-tenancy). Consider encryption-at-rest and active-tenancy-only. `prisma/schema.prisma:77-79`, `tenancies/tenancies.service.ts:127-140`
- [ ] **[LOW]** CSV formula injection: tenant-editable names flow unescaped into arrears CSV (`=`/`+`/`@` prefixes) opened in Excel. `reports/reports-csv.ts:19-38`
- [ ] **[LOW]** Login timing oracle (bcrypt skipped for unknown emails) — add a dummy-hash compare. `auth/auth.service.ts:90-101`
- [ ] **[LOW]** `POST /notifications/devices` re-points any known FCM token to the caller — hijack/DoS of push routing if a token leaks. `notifications/notifications.service.ts:45-52`
- [ ] **[LOW]** `prisma/seed.ts` ships fixed credentials with no production guard — enforce `NODE_ENV !== 'production'` in code, not just DEPLOY.md prose. `prisma/seed.ts`
- [ ] **[LOW]** Most free-text fields lack `@MaxLength` (register name/phone, ticket description, comments, reject/void reasons…) — multi-KB strings land in rows and notification bodies. `auth/dto/auth.dto.ts`, `tickets/dto/tickets.dto.ts:27`
- [ ] **[LOW]** Public `POST /waitlist` upserts by email — anyone can overwrite an existing lead's name/message. `waitlist/waitlist.service.ts:15-37`

### Add — missing features

- [ ] **[MED]** `mustChangePassword` rotation for admin-issued temp passwords (create-owner / reset-password). `admin/admin.service.ts:87-104,141-157`
- [ ] **[MED]** Email verification at registration (typo'd email = permanent login + broken email fallback). `auth/auth.service.ts`
- [ ] **[MED]** Pagination on the unpaginated lists: owner-wide bills, tenant bills, tickets (both), tenancies, orders, catalog; notifications hard-cap 100 with no cursor. (Payments + admin lists already paginate — copy that pattern.) `bills/bills.service.ts:53-107`, `tickets/tickets.service.ts:107-125`
- [ ] **[MED]** Recurring non-rent billing (utility templates / meter readings) — utilities are manual one-off EXTRA bills every month. `bills/bills.service.ts:29-51`
- [ ] **[MED]** Deposit/advance settlement at move-out (apply to arrears / record refund) — today just a free-text note; `depositHeld`/`advanceHeld` never touch the ledger. `tenancies/tenancies.service.ts:181-199`
- [ ] **[MED]** Broaden audit logging: `createOwner` itself isn't audited, and no money-path action (payment accept/reject, void, rent edit, archive) leaves a trail despite disputes being the obvious use case. `admin/admin.service.ts:46-51`
- [ ] **[LOW]** Search/filter beyond status enums (tenant-name search, bill date ranges, per-house filter). `*/dto/*`
- [ ] **[LOW]** Per-payment receipt artifact (accepted payments produce only a notification; SOA is PRO-gated). `payments/*`
- [ ] **[LOW]** Invite-code lifecycle: list/revoke endpoints, configurable TTL, cleanup of used/expired codes. `tenancies/tenancies.service.ts:75-94`
- [ ] **[LOW]** `RoomItem.photoPath` is dead schema — room-inventory photos unimplemented end-to-end. Implement or drop. `prisma/schema.prisma:144-157`
- [ ] **[LOW]** Per-device logout (`POST /auth/logout` revokes all sessions). `auth/auth.service.ts:122-124`

### Improve — quality / perf / ops

- [ ] **[MED]** No graceful shutdown — `app.enableShutdownHooks()` never called; SIGTERM kills in-flight requests and skips Prisma disconnect. `main.ts`
- [ ] **[MED]** Reminder cron is O(all live bills) daily with a per-bill dedup `findFirst` on an unindexed JSON path — add a `(billId, type)` dedup table or JSONB GIN index. `bills/due-date-reminders.cron.ts:44-92`
- [ ] **[MED]** "Exactly one API instance" cron constraint is comment-only — add leader election / advisory lock before ever scaling replicas. `docker-compose.prod.yml:66-67`
- [ ] **[LOW]** Retention jobs for unbounded tables: expired RefreshTokens, used InviteCodes, read Notifications, dead DeviceTokens. `prisma/schema.prisma`
- [ ] **[LOW]** Missing FK indexes: `InviteCode.tenancyId`, `TicketPhoto.ticketId`. `prisma/schema.prisma:187-196,263-270`
- [ ] **[LOW]** Whole-table in-memory aggregation (owner bills + payments, dashboard ~6 sequential queries, admin owner-detail) — move to SQL aggregation as volume grows. `dashboard/dashboard.service.ts:84-109`
- [ ] **[LOW]** Map Prisma race errors (P2002/P2025) to 409/404 in the exception filter instead of generic 500s. `common/all-exceptions.filter.ts`
- [ ] **[LOW]** Enable TS strict flags (`noImplicitAny` is off — in money code). `backend/tsconfig.json:21-23`
- [ ] **[LOW]** Raise coverage gates (pinned 41–46%); add e2e for auth refresh races, `/files` ACL matrix, ordering lifecycle, admin endpoints; wire or retire the manual `smoke-*.mjs` scripts. `backend/package.json:95-102`
- [ ] **[LOW]** API versioning (`/v1`) before mobile clients are widely installed. `main.ts`
- [ ] **[LOW]** Notification fan-out is fire-and-forget (no retry/queue) — transient FCM/SMTP failures drop delivery permanently. `notifications/notification-delivery.service.ts:25-68`
- [ ] **[LOW]** Compose logging has no rotation (`max-size`); DB RPO is 24 h (nightly dump) — consider WAL archiving when money volume justifies. `docker-compose.prod.yml`

---

## 2) Flutter app

### Fix — bugs & correctness

- [ ] **[HIGH]** Non-null `state.extra` casts crash on cold deep links / notification taps: `/t/home/order`, `/t/home/orders`, `/profile/edit`, `tenancy/:id/identity`. Fetch-by-id fallbacks needed (also a prerequisite for push). `app_router.dart:181,211,220,469`
- [ ] **[MED]** `refreshDioProvider` has no timeouts — one hung `/auth/refresh` blocks every queued 401 retry indefinitely (QueuedInterceptor). `core/api/api_client.dart:59-61`
- [ ] **[MED]** Accept/reject payment invalidates only payment providers — bills, bill detail, and dashboard stay stale (tabs stay alive under `StatefulShellRoute`). Mirror `_voidBill`/AddCharge invalidation. `payment_review_screen.dart:72-91`
- [ ] **[MED]** Same invalidation gap for order confirm/cancel (creates/voids a bill) and move-out/archive (frees occupancy, dashboard/subscription stale). `owner_orders_screen.dart:89-102`, `room_detail_screen.dart:373-378`
- [ ] **[MED]** Failed `loadMore` wipes the payment-history tab (missing `skipError: true`, contradicting the in-code comment) and loses scroll position; no tail retry. `payments_providers.dart:79-84`, `payments_screen.dart:133`
- [ ] **[MED]** `ImagePicker.pickImage` un-caught at all 4 call sites — permission-denied `PlatformException` gives zero feedback. `edit_profile_screen.dart:66`, `submit_payment_screen.dart:71`, `new_ticket_screen.dart:66`, `guest_form_screen.dart:82`
- [ ] **[MED]** Clearing deposit/advance on tenancy edit silently keeps the old value (empty → key omitted from PATCH; only "0" works). `tenant_form_screen.dart:87-88,107-108`
- [ ] **[LOW]** `receiveTimeout`/`sendTimeout` fall through to the generic error message instead of the connection hint. `api_client.dart:201-204`
- [ ] **[LOW]** Amount validators reject comma input ("1,500") — strip commas for PH users. `submit_payment_screen.dart:142-146`, `add_charge_screen.dart:118-125`
- [ ] **[LOW]** Submit payment doesn't warn when amount exceeds `bill.remaining`. `submit_payment_screen.dart:142`
- [ ] **[LOW]** Ticket thread never refreshes passively (no pull-to-refresh/polling on the thread). `ticket_detail_screen.dart:148`
- [ ] **[LOW]** Register screen omits the error haptic + banner treatment login has. `register_screen.dart:52-56`
- [ ] **[LOW]** Dead cart plumbing: `CartState.note`/`setNote` unused (sheet uses a local controller). `ordering_providers.dart:31-73`

### Add — missing features

- [ ] **[HIGH]** House editing is unreachable dead UI — `HouseFormScreen` supports edit and the repository method exists, but nothing pushes it with `extra`; owners can never fix a house name/address (and there's no house archive). `rooms_screen.dart:40,80`, `house_detail_screen.dart`
- [ ] **[HIGH]** Onboarding (coach marks + FAQ) — designed in the onboarding plan, nothing built; no first-run guidance or help surface at all.
- [ ] **[MED]** FCM push integration — backend delivery layer already exists (firebase-admin, device-token registry, email fallback, env-gated); the app never registers tokens. Add `firebase_messaging`, permission prompt, token registration, and tap→deep-link handling (needs the `state.extra` fixes above). In-app 60 s poll remains the stopgap.
- [ ] **[MED]** Search/filter/sort where lists stop scaling at ~50 items: rooms tab, owner tickets, owner bills (status chips only), notifications, pending payments.
- [ ] **[MED]** Pagination for `myBills` (grows monthly forever), `ownerBills`, both ticket lists, notifications — copy the payment-history cursor implementation.
- [ ] **[MED]** Empty states aren't scrollable → no pull-to-refresh on empty lists (violates MASTER.md); affects bills, my-room, tickets, rooms, notifications, payments, orders, catalog.
- [ ] **[MED]** Localization groundwork: zero l10n infra, hand-rolled plurals, hardcoded English everywhere — at minimum centralize strings for a future Filipino pass. `formats.dart`
- [ ] **[LOW]** Profile screen: app-version/about row, help/support, terms & privacy links (store requirement), and account deletion (Google Play requirement for account-based apps). `profile_screen.dart`
- [ ] **[LOW]** App-update prompt / minimum-version gate.
- [ ] **[LOW]** Portrait lock (iOS allows landscape; layouts are portrait-designed). `ios/Runner/Info.plist`

### Improve — UX & polish

- [ ] **[MED]** Brand hygiene: `MaterialApp(title: 'Boarding House')`, pubspec description "A new Flutter project." `main.dart:41`, `pubspec.yaml`
- [ ] **[MED]** Splash: white flash + bare spinner on every cold start (stock `launch_background.xml`, white even in dark mode) — add branded native splash. `app_router.dart:152-155`
- [ ] **[MED]** Error-surface consistency (banner vs red text vs snackbar); `arrears_aging_screen.dart:102` leaks the raw exception string.
- [ ] **[MED]** Notification swipe-dismiss permanently DELETEs with no confirm and no Undo — the only unconfirmed destructive swipe in the app, contrary to DESIGN.md's swipe contract. `notifications_screen.dart:42-58`
- [ ] **[LOW]** Revenue chart is decoration: touch disabled, no y-axis labels — values unreadable. `revenue_chart.dart:52,66-67`
- [ ] **[LOW]** Ad-hoc `TextStyle`s crept into newer screens against MASTER.md. `arrears_aging_screen.dart:125`, `owner_orders_screen.dart:172`, `tenant_catalog_screen.dart:174-176`
- [ ] **[LOW]** Success feedback missing on move-out / archive-room / remove-guest (errors snackbar, success silent). `room_detail_screen.dart:373-388`
- [ ] **[LOW]** Logout blocks up to 10 s offline with no progress feedback. `profile_screen.dart:90-93`
- [ ] **[LOW]** `formatPeso` renders "₱1,500.5" — money should always show 0 or 2 decimals. `formats.dart:3,10`
- [ ] **[LOW]** Forms validate on submit only (MASTER.md prescribes validate-on-blur + focus first invalid).
- [ ] **[LOW]** `Image.memory` without `cacheWidth` decodes 1600 px proofs into 44 dp tiles. `auth_image.dart:54`
- [ ] **[LOW]** Alerts badge wired by string match `tab.label == 'Alerts'`. `role_shell.dart:55`
- [ ] **[LOW]** No GoRouter `errorBuilder` — unknown routes show the stock error page. `app_router.dart:120`

### Code quality & release readiness

- [ ] **[MED]** Launcher icon master is visibly upscaled (soft edges at 1024 px) — regenerate from a clean vector before store submission, *after* the blue-vs-teal decision (icon, `colors.xml`, launcher config all bake in blue). `app/assets/logo/icon_master.png`
- [ ] **[MED]** Set `minSdk = 23` explicitly (resolves to 21; flutter_secure_storage needs 23+ per the file's own comment). `android/app/build.gradle.kts:28-29`
- [ ] **[MED]** Version still `1.0.0+1`; no dev/prod flavors; default `API_BASE_URL` is emulator-only cleartext `http://10.0.2.2:3001` — a release built without dart-defines silently targets an unreachable host. Fail fast in release mode or bake a prod default. `api_client.dart:9-12`
- [ ] **[MED]** `riverpod_lint`/`custom_lint` installed but the analyzer plugin is never enabled — all Riverpod lints dormant. `analysis_options.yaml`
- [ ] **[MED]** Test gaps: router redirects/guards, `PaymentHistory.loadMore` (would have caught the skipError bug), `BrandController`, lifecycle refresher, form validation; no goldens. (95 tests exist and are good — but the suite is currently unrunnable; see §0 toolchain.)
- [ ] **[LOW]** Dead code: unused `cached_network_image` dep, duplicate `updateTenantProfile` (profiles vs rooms repo), `AppTheme.light()/dark()` only used by a test.
- [ ] **[LOW]** `DashboardScreen` lives in `features/subscription/presentation/` while its widgets live in `features/dashboard/`.
- [ ] **[LOW]** `_SectionError`/`_Hint`/`_DetailRow` copy-pasted across 4 screens — extract to `core/widgets/`.
- [ ] **[LOW]** `PaymentsRepository.findById` walks every page to resolve one payment — add backend `GET /payments/:id`. `payments_repository.dart:37-47`

---

## 3) Admin web (Next.js)

### Fix — bugs & correctness

- [x] **[MED]** ~~Transient backend failure during refresh permanently kills the session~~ ✅ Fixed 2026-07-05 alongside the §0 refresh-race fix: `tryRefresh()` clears only on 401/403; 5xx/network keeps the cookies. `admin/lib/api.ts`
- [ ] **[MED]** `tierPaidThru` is a full ISO timestamp where the UI assumes `YYYY-MM-DD`: raw ISO renders in the detail header, and the manage-subscription date input renders *empty* (admin can't see the current paid-thru). `slice(0,10)` on receipt or serialize date-only. `owner-detail.tsx:151-153`, `manage-subscription-dialog.tsx:33,41`
- [ ] **[MED]** Status/tier filters and column sorts operate only on the loaded 20-row page (search/pagination are server-side; refine is client-side) — counts read wrong, sort is per-page. Push params down to `listOwners`. `owners-dashboard.tsx:160-189`, `backend/src/admin/admin.service.ts:112-138`
- [ ] **[MED]** Inconsistent 401 handling: list views redirect to `/login`, but every mutation dialog just toasts "Unauthorized" noise. `owner-actions.tsx:36-45`, `create-owner-dialog.tsx`, etc.
- [ ] **[LOW]** Stale logged-out tab renders "Unexpected token '<'" — middleware 307s `/api/*` to `/login` HTML; exclude `/api` from the matcher. `admin/middleware.ts:25`
- [ ] **[LOW]** Malformed JSON body crashes the login route (`await req.json()` unguarded → 500). `admin/app/api/auth/login/route.ts:5`
- [ ] **[LOW]** StatCards skeleton forever on owners-request error; upgrade-request failures display as "0 pending". `stat-cards.tsx:70-81`, `use-upgrade-requests.ts:24-26`
- [ ] **[LOW]** Overdue computed in the admin's local timezone vs Manila backend — disagreement near midnight for non-PH admins. `admin/lib/tiers.ts:25-40`
- [ ] **[LOW]** "Activate" has no confirm and no in-flight guard (inconsistent with suspend/reset). `owner-actions.tsx:113-117`

### Security

- [ ] **[MED]** Next.js pinned at 14.2.15 — behind the middleware-authorization-bypass fix (CVE-2025-29927, patched in 14.2.25) and image/cache advisories. Bump (same for `web/`). `admin/package.json:19`
- [ ] **[MED]** Logout doesn't revoke the server-side refresh token once the access cookie lapsed — the 30-day token stays valid after "logging out"; only browser cookies are cleared. `admin/lib/api.ts:65-75`
- [ ] **[MED]** BFF sends no `X-Forwarded-For`, so the backend's 5/min per-IP throttle buckets all admin logins under Vercel egress IPs — an attacker spraying login locks out the real admin while never being throttled themselves. `admin/lib/api.ts:41-62`
- [ ] **[LOW]** CSRF rests solely on `sameSite=lax` — add an Origin check or token as a second layer on mutating routes. `admin/lib/api.ts:19-24`
- [ ] **[LOW]** No security headers (CSP, frame-ancestors, Referrer-Policy, nosniff). `admin/next.config.mjs`
- [ ] **[LOW]** 30-day rolling refresh for a super-admin console — consider a shorter absolute/idle cap; `__Host-` cookie prefix; `noindex` on the login page. `admin/lib/constants.ts`, `admin/app/layout.tsx:6-9`

### Add — missing features

- [ ] **[MED]** Edit owner name/email/phone after creation (no endpoint, no UI — a typo'd email means recreating the account). `backend/src/admin/admin.controller.ts`
- [ ] **[MED]** Audit log shows no actor — `actorId` is stored/returned but there's no Who column; meaningless the moment a second admin exists. Also add CREATE_OWNER to `AuditAction`. `audit-log-view.tsx:157-190`
- [ ] **[MED]** Owner detail page is read-only — actions (reset/suspend/subscription) exist only in the list row's kebab menu. `owner-detail.tsx`
- [ ] **[MED]** Admin account self-service: no password change for any role; admin management is CLI-only (`npm run create-admin`). `backend/src/create-admin.ts`
- [ ] **[LOW]** Handled upgrade-requests history view (backend supports `?status=HANDLED|ALL`; hook only fetches PENDING). `use-upgrade-requests.ts:17`
- [ ] **[LOW]** Platform-stats endpoint (houses/tenants/bills totals) — overdue KPI currently downloads every overdue row to `.length` it. `owners-dashboard.tsx:114-122`
- [ ] **[LOW]** Invite-code lookup/void for support; document the suspend-only (no delete) owner lifecycle.

### Improve — UX / brand / quality

- [ ] **[MED]** Teal rebrand targets (once §0 decision lands): `--primary`/`--ring` in both `:root` and `.dark` of `admin/app/globals.css` (lines 17, 31, 42, 57), warm neutrals, `admin/public/stayna-logo.png`. Amend `design-system/MASTER.md` first (it still documents `#0095F6` as THE accent).
- [ ] **[MED]** No web font actually loads — `--font-inter` is referenced but never loaded (silently renders system-ui); load Plus Jakarta Sans via `next/font` when rebranding. `admin/app/globals.css:9-10`, `admin/app/layout.tsx`
- [ ] **[MED]** No favicon/app icon at all (`public/` has only the logo PNG; metadata declares none). `admin/app/`
- [ ] **[MED]** Extract a shared client fetch helper — fetch/JSON/error-extraction is copy-pasted (the `Array.isArray(m)` dance ×3), 401 handling diverges, responses are blind `as` casts. `admin/components/*`
- [ ] **[LOW]** Audit table truncates target ids to 8 chars with no copy affordance while the filter needs the exact full id. `audit-log-view.tsx:181`
- [ ] **[LOW]** Paid-thru formatted in the list but raw in the detail header; hardcoded `text-amber-600` bypasses tokens (add `--warning` per MASTER.md). `owner-detail.tsx:151,168`
- [ ] **[LOW]** Owner rows aren't clickable (only the name link + small icon). `owners-dashboard.tsx:321-407`
- [ ] **[LOW]** README stale (omits audit-logs/owner-detail/upgrade-requests/SOA routes; "never reads operational data" claim contradicted by the drill-down). `admin/README.md`
- [ ] **[LOW]** Zero tests (the auth-critical `apiFetch` refresh logic and login role-gate are untested). `admin/package.json`
- [ ] **[LOW]** `API_BASE_URL` silently falls back to localhost in prod (warn-only) — hard-fail the boot; middleware matcher hardcodes public filenames. `admin/lib/api.ts:4-11`, `admin/middleware.ts:25`

---

## 4) Landing page (web/)

### Fix

- [ ] **[MED]** Pricing bullet "Reporting & ordering (coming soon)" is stale — both are shipped and Pro-gated. `web/components/sections/Pricing.tsx:41`
- [ ] **[MED]** FAQ claims "nothing to install" — false for a sideloaded APK with no store listing; reword honestly. `web/components/sections/Faq.tsx:29`
- [ ] **[MED]** WCAG AA contrast failures: `ink-faint` #A8A8A8 on #FAFAFA (~2.3:1) for meaningful copy; white-on-`clay` buttons ~3.4:1; `text-clay` links ~3.4:1. (Note: teal #0D9488 also fails for text — the rebrand needs a darker text-accent shade.) `Hero.tsx:53`, `Button.tsx:11`, `WaitlistCta.tsx:190,250`, `Footer.tsx:34,54`
- [ ] **[MED]** Old-blue hexes hardcoded outside tokens (survive a token-level rebrand): focus ring + selection in `globals.css:23,29`, two in `opengraph-image.tsx:25,40`, blue favicon `web/app/icon.png`.
- [ ] **[LOW]** Dead code: `TicketThread.tsx` never imported (the only tickets visual — use or delete); `Reveal`'s `id` prop unused.
- [ ] **[LOW]** "© 2026" hardcoded. `Footer.tsx:54`
- [ ] **[LOW]** Next.js 14.2.15 (same bump as admin); `eslint.ignoreDuringBuilds` set (CI does lint, so low). `web/package.json`, `web/next.config.mjs:6`

### Add — missing pages & features

- [ ] **[HIGH]** `robots.ts` + `sitemap.ts` — no crawler affordances at all. `web/app/`
- [ ] **[MED]** Analytics — zero measurement on a conversion-focused waitlist page (can't see traffic or drop-off). `web/app/layout.tsx`
- [ ] **[MED]** JSON-LD structured data: `FAQPage` (data already sits in `Faq.tsx`), `Organization`/`SoftwareApplication`. `web/app/page.tsx`
- [ ] **[MED]** Custom `not-found.tsx` (currently Next's unbranded default).
- [ ] **[MED]** Download/install page for onboarded users — APK sideload instructions + current version, linkable (can be unlisted while invite-only). `web/app/download/`
- [ ] **[MED]** Rate limiting + length caps on the waitlist API (honeypot only today) before forwarding to backend/webhook/email. `web/app/api/waitlist/route.ts`
- [ ] **[MED]** Social proof once real owner quotes exist (TrustStrip is a claim, not proof) — don't fabricate. `TrustStrip.tsx`
- [ ] **[LOW]** `apple-icon`, web manifest, `themeColor`/viewport metadata; skip-to-content link; changelog page.

### Improve — brand / content / SEO

- [ ] **[HIGH]** Landing rebrand execution (post-§0): swap the `clay` token set in `web/tailwind.config.ts:14-31`, warm the neutrals, regenerate `icon.png` from the new logo. Good news: all five phone mockups are token-driven JSX (no PNG screenshots) — they flip automatically.
- [ ] **[MED]** Typography decision: landing uses Fraunces + Inter while the brand font is (to become) Plus Jakarta Sans — adopt Jakarta for `font-sans` or accept a marketing-only serif. Either way, mockup phone screens should render sans (the real app never shows a serif). `web/app/layout.tsx:7-17`, `mockups/*`
- [ ] **[MED]** Advertise shipped features the page omits: catalog ordering, arrears/aging report (Pro), and owner branding presets (genuinely differentiating). `Features.tsx`, `Pricing.tsx`
- [ ] **[MED]** PH-market contact channel: only `mailto:hello@stayna.app` — add Messenger/Viber, and confirm that mailbox actually exists before launch. `Footer.tsx:55`
- [ ] **[LOW]** Privacy page: add Data Privacy Act (RA 10173) / NPC framing when the real policy is written.
- [ ] **[LOW]** `Reveal` animates on mount, not scroll-into-view — below-fold entrances finish unseen; a CSS/IO version would also drop the ~30 kB framer-motion dep. `Reveal.tsx:14-18`
- [ ] **[LOW]** 85 KB PNG served as favicon — export proper sizes; OG image renders in Georgia, not the brand font; add `alternates.canonical`. `web/app/icon.png`, `opengraph-image.tsx:20`
- [ ] **[LOW]** `/privacy`/`/terms` links are plain `<a>` (full reloads) — use `next/link`; mobile menu lacks scroll-lock/focus-trap. `Footer.tsx`, `Nav.tsx:67-85`

---

## 5) Cross-cutting & process

- [ ] **[MED]** Make CI blocking — `.github/workflows/ci.yml` already runs all four surfaces (Flutter analyze+test, admin lint+build, web lint+build, backend coverage) but is named/treated as "advisory"; failures don't gate merges or deploys.
- [ ] **[MED]** Doc reconciliation: `DESIGN.md` §Toolchain pins are stale (see §0); `admin/README.md` and `web/README.md` drift; specs written before 2026-06-15 contradict shipped behavior in places.
- [ ] **[LOW]** Automated Play internal-track builds (versioned, signed) once release signing exists.
- [ ] **[LOW]** Memory/runbook hygiene: `DR-RUNBOOK.md` restore drill should be exercised on a schedule (backup automation itself is done).

---

## 6) Roadmap items still open (deliberate deferrals — from PHASE3.md / ASSESSMENT.md)

**Phase 3 remainder**
- [ ] Reporting 3.2 later increments: standalone revenue report + export, occupancy/revenue trends over time, per-house P&L (requires an expense model first), tenant-facing summaries, scheduled/emailed exports, XLSX, date-range/per-house export filters.
- [ ] Ordering fast-follows: recurring add-ons (monthly wifi — mirrors the rent cron), stock/inventory counts, refunds, delivery time-slots, discounts/promotions, admin-web ordering visibility.
- [ ] 3.4 KYC / ID-document capture (not yet specced).
- [ ] Over-cap extras: auto-lock on downgrade, bulk "lock all over-cap", admin-side lock management.

**Phase 4 (demand-driven — keep last)**
- [ ] HA: managed Postgres, externalize in-process crons (queue/scheduler) so the API can run >1 instance.
- [ ] Self-serve owner signup + payment gateway (GCash/card) + subscription automation (proration, dunning, receipts).
- [ ] i18n (English + Filipino) building on the string-centralization item in §2.
- [ ] Web owner portal / public API / tenant self-declared guests.

---

## Appendix — verified solid (don't re-fix)

- **Backend:** rotated SHA-256-hashed single-use refresh tokens; suspend kills sessions; no IDOR found across all modules checked; strict file-serving ACL + traversal guards + size caps; global ValidationPipe; Decimal money end-to-end; Manila-timezone handling correct; cron idempotency (void interaction aside); nightly pg_dump→S3 with restore script + systemd timer + DR runbook; request-id correlation + structured JSON logs; Sentry/FCM/SMTP/S3 cleanly env-gated.
- **App:** single-flight token refresh (11 tests); near-universal loading/error/empty states; flawless controller disposal; confirm-gated money actions; model cursor pagination in payment history; a11y baseline (semantics, tooltips, reduced-motion, text-scale clamp, ≥48 dp); complete dark mode incl. per-owner brand palettes; client-side image compression; auth-fetched private images purged on sign-out.
- **Admin:** httpOnly/secure/lax cookie BFF with tokens never in client JS; middleware covers every page with real authz server-side; skeleton/empty/error states on all lists; double-submit guards; credential dialog can't be accidentally dismissed; full dark mode; the asked-about features (search, pagination, owner drill-down, audit-log UI, SOA viewer, upgrade queue) already exist.
- **Web:** waitlist pipeline (validation, honeypot, backend persistence + webhook/Resend); pricing/limits verified exact against `tier-config.ts`; PH-market fit (₱, GCash framing, `en_PH`); no raster screenshots (token-driven JSX mockups); self-hosted fonts; metadata/OG baseline.
