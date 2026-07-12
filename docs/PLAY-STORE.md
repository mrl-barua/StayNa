# Play Store Distribution & Payments Compliance

**Audience:** the StayNa operator. **Scope:** how the Android app is distributed today, what
changes for a Play Store listing, and — the core of this doc — how StayNa keeps its ₱
subscription billing compliant with Google Play policy while staying entirely off-app.

Every claim below is grounded in the current code and docs (`app/`, `backend/`, `web/`,
`IMPROVEMENTS.md`). Where something is still an operator action, it's called out explicitly.

---

## 1. Current distribution

StayNa is **not yet on the Play Store**. Distribution today is invite-only APK sideload,
described to end users on the marketing site at `web/app/download/page.tsx`:

1. The StayNa team (or a tenant's owner) sends the Android APK directly, plus login
   credentials or an invite code.
2. The user allows "install from unknown sources" once, installs, and opens the app.
3. If someone onboarded hasn't received the file, they email `hello@stayna.app` to request it
   (`mailto:hello@stayna.app?subject=StayNa%20app%20request` button on the download page).

The download page already tells users "A Google Play listing is coming" — so the plan is public
before it's built.

**Release signing is wired but the keystore doesn't exist yet.** `app/README.md` documents the
one-time setup:

- Release builds read `android/key.properties` (git-ignored). Without it, release builds silently
  fall back to **debug signing** with a build warning — fine for local testing, not distributable.
- The operator generates a keystore with `keytool -genkey ...`, creates `android/key.properties`
  pointing at it, and backs up the keystore + passwords somewhere safe and private. **Losing the
  keystore means losing the ability to push updates to an existing Play listing** — this is the
  single highest-stakes manual step in this whole document.

**Play internal track: the CI job is built, it just needs the keystore.** `.github/workflows/play-internal.yml`
runs on `workflow_dispatch` (optional `version_name` input) or a `v*` version tag, builds a
versioned, RELEASE-signed `.aab` with `flutter build appbundle`, verifies the release signing
actually took (fails the run if Gradle's debug-signing fallback fired), and uploads the bundle as
a workflow artifact. If a Play service-account secret is also configured it uploads straight to the
Play internal track; without it, the workflow still succeeds and you download the signed `.aab`
from the run and upload it by hand. It builds nothing until the keystore secrets below exist —
without them the very first run fails immediately with the exact secret names still missing,
rather than silently shipping a debug-signed bundle. The app already reads `GET /meta/app-version`
and gates on `minBuild`/`latestBuild` (app-update-prompt machinery is already live, independent of
which channel serves the build).

**Secrets/variables the operator configures** (Settings → Secrets and variables → Actions, once
the keystore from §5 below exists):

| Name | Kind | Purpose |
|---|---|---|
| `ANDROID_KEYSTORE_BASE64` | secret | `base64 -w0 stayna-release.jks` of the upload keystore |
| `ANDROID_KEYSTORE_PASSWORD` | secret | keystore (store) password |
| `ANDROID_KEY_ALIAS` | secret | key alias inside the keystore (e.g. `stayna`) |
| `ANDROID_KEY_PASSWORD` | secret | key password |
| `PROD_API_BASE_URL` | secret or repo variable, optional | API host baked into the release build via `--dart-define`; defaults to the production API (`https://stayna.devmarl.tech`) if unset |
| `PLAY_SERVICE_ACCOUNT_JSON` | secret, optional | Play Console service-account JSON key (Release Manager access) — only needed to auto-upload to the internal track instead of artifact-only |

The first four are required for any release-signed build; the workflow refuses to run without
them. The last two are optional — the workflow degrades gracefully (defaults the API host, skips
the Play upload step) when they're absent.

## 2. Data safety / account deletion

Google Play's Data Safety form and its account-deletion policy both require: an in-app way for a
user to delete their account and data, without needing to go to a website. StayNa has this,
shipped and tested:

- **Backend:** `DELETE /auth/account` (`backend/src/auth/auth.controller.ts`), implemented in
  `AuthService.deleteAccount` (`backend/src/auth/auth.service.ts`). It requires the caller's
  current password. On success:
  - The `User` row is soft-deleted (`active=false`, `deletedAt` stamped) — access tokens die
    immediately via the active-session check.
  - PII is anonymized in place: name → "Deleted user", email replaced with a unique tombstone
    (frees the real address to re-register later), phone/avatar/permanent address/ID
    type/ID number cleared, password hash replaced with a value that can never match.
  - All refresh tokens, device (push) tokens, password-reset codes, email-verification codes, and
    the user's own notifications are deleted outright.
  - **Bills and payments — the financial ledger — are deliberately preserved**, matching the
    published privacy policy (`web/app/privacy`, "Retention & deletion" section): a `DELETE_ACCOUNT`
    audit row is written atomically with the change.
  - Guardrails: a tenant with an `ACTIVE` tenancy, or an owner with any non-archived tenancy, gets a
    `409` explaining they must wind those down first (real people depend on the account).
- **App:** Profile → **Delete account** (`app/lib/features/profile/presentation/delete_account_screen.dart`).
  The user must type the confirmation word `DELETE` and enter their password before the
  danger-styled submit button enables; backend `409`s surface verbatim so the user understands the
  precondition they need to clear.

**Mapping to the Play Data Safety form:**

| Form question | Answer, grounded in the above |
|---|---|
| Can users request data deletion? | Yes, in-app, self-service, no waiting on support. |
| Is data deleted or anonymized? | PII anonymized immediately; financial ledger rows are retained (not raw PII — see below) for legal/accounting reasons, consistent with the privacy policy. |
| What data is collected? | Account details (name/email/phone/bcrypt password), tenancy/billing records, payment-proof images, maintenance tickets, optional ID/address fields the *owner* enters about a tenant, device push token, crash/error reports (Sentry). See `web/app/privacy/page.tsx` for the full, user-facing breakdown — use it as the source when filling the form's per-category checkboxes. |
| Is data encrypted in transit? | Yes — HTTPS via Caddy in production (see `DEPLOY.md`, not modified by this doc). |

## 3. Support surfaces

- **In-app:** Profile → **Help & support** row shows `hello@stayna.app` and opens a `mailto:`
  intent (`app/lib/features/profile/presentation/profile_screen.dart`).
- **Website:** the footer and FAQ both link `mailto:hello@stayna.app`
  (`web/components/sections/Footer.tsx`, `web/components/sections/Faq.tsx`), and the waitlist
  form's error state also points there.
- **Operator action required:** `IMPROVEMENTS.md` flags that `hello@stayna.app` is the *only*
  contact channel today and that its existence needs to be confirmed before launch (no
  Messenger/Viber yet). Play Console's store listing requires a working support email/URL —
  **confirm this mailbox is live and monitored before submitting the listing.**

## 4. Payments compliance (the "payment template")

### 4.1 What StayNa sells and how it's paid

Three subscription tiers, priced and gated per `PHASE1.md` and mirrored in the app
(`app/lib/features/subscription/domain/models.dart`):

| Tier | Price / month | Limits |
|---|---|---|
| Free | ₱0 | 1 house, 5 rooms |
| Standard | ₱99 | 5 houses, unlimited rooms |
| Pro | ₱299 | Unlimited houses and rooms, + Ordering/Reporting/SOA export |

Payment happens **entirely off-app**: an owner pays the operator directly via GCash or bank
transfer, arranged outside the app. There is no in-app purchase flow, no card entry, no Play
Billing integration. The admin console (Next.js, `admin/`) is the only place a tier or paid-through
date changes, via `PATCH /admin/owners/:id/subscription` (`backend/src/admin/admin.controller.ts`
→ `AdminService.setSubscription`), which takes a tier and/or a `tierPaidThru` date.

### 4.2 How the app avoids in-app-purchase steering

This is the part Google Play scrutinizes: an app that lets users pay for something *inside* the
app, or that pushes users toward paying, without going through Play Billing, can be rejected under
Play's payments policy. StayNa's app behavior was deliberately built (this wave) to stay on the
right side of that line:

- **Free tier → external only.** The Free tier's "Upgrade" / "See plans & pricing" action does not
  raise any in-app request. It opens the marketing site's pricing section
  (`https://stayna.app/#pricing`) in the device's external browser
  (`launchUrl(..., mode: LaunchMode.externalApplication)` in the dashboard screen, mirroring the
  same external-link pattern already used for Profile's About/Help/Terms/Privacy rows). A user on
  Free never sees an in-app "buy this" affordance — they're handed off to the website, same as any
  app describing a real-world service priced elsewhere.
- **Paid tiers → requests, not purchases.** An owner already on Standard or Pro can raise an
  in-app **upgrade** or **downgrade** request (`POST /subscription/upgrade-request`,
  `POST /subscription/downgrade-request`) — these only notify the admin; no money moves and no
  tier changes until the operator acts in the console. This is a request/approval workflow, not a
  purchase flow.
- **Cancel-at-period-end, shipped this wave.** `POST /subscription/cancel` marks
  `subscriptionCancelledAt` on the owner; the tier keeps working through the existing
  `tierPaidThru` date (or immediately if none is set), and the daily maintenance cron
  (`backend/src/maintenance/maintenance.cron.ts` → `runAutoDowngrades` →
  `SubscriptionService.autoDowngradeOwner`) automatically drops the owner to Free once that date
  lapses — no manual admin step needed to enforce the cancellation. `POST /subscription/resume`
  reverses a pending cancellation before it takes effect. The app surfaces `cancelAtPeriodEnd` and
  `cancelsAt` on the subscription model so the owner sees the pending change.

**Why this keeps StayNa aligned with Play's payments policy:** Play requires Play Billing for
purchases of **in-app digital content** (extra lives, digital subscriptions to app-only content,
premium features unlocked inside the app). It does **not** require Play Billing for payment of
**physical goods or real-world services** consumed outside the app — the standard example is rent,
utilities, or a SaaS tool that manages a real-world business, which is exactly what StayNa is:
software that helps an owner run boarding houses, priced by scale (houses/rooms), settled the way
Philippine SMEs already pay each other (GCash, bank transfer). Because the app never collects
payment, never unlocks content *as a reward for paying in-app*, and routes the one "pay us" moment
(Free → paid) to an external website, there's no in-app purchase surface for Play Billing to apply
to in the first place.

### 4.3 The payment template — operator runbook

When an owner subscribes or renews, follow this sequence every time:

1. **Request received.** The owner reaches out (in response to the external pricing page, an
   in-app upgrade request notification, or directly) asking to subscribe or renew a tier.
2. **Send payment instructions.** Reply with a message using this template (swap in the real
   GCash/bank details):

   > Hi [owner name] — here's how to pay for StayNa [Standard ₱99 / Pro ₱299] per month:
   >
   > **GCash:** send to `[GCash number/name placeholder]`
   > **Bank transfer:** `[bank name, account name, account number placeholder]`
   >
   > Please send a screenshot of the confirmation to `hello@stayna.app` (or reply here) once paid,
   > and let us know how many months you're covering. We'll activate your plan within [X hours] of
   > confirming payment.

3. **Verify payment.** Confirm the GCash/bank confirmation screenshot or reference number matches
   the expected amount for the tier and duration requested.
4. **Set tier & paid-through date in the console.** In the admin console, open the owner and use
   the subscription action, which calls `PATCH /admin/owners/:id/subscription` with the new tier
   and `tierPaidThru` (the date the paid period ends).
5. **Owner sees the plan reflected in-app.** The app's `GET /subscription` (`mine`) reflects the new
   tier, caps, and `tierPaidThru` immediately — no app update or re-login needed. If the owner had a
   pending upgrade/downgrade request, the operator applying the tier change resolves it.

If the owner later cancels, no operator step is required to enforce it — the owner's in-app
`Cancel subscription` action plus the daily auto-downgrade cron handles the drop to Free on
schedule (§4.2). The operator only needs to act again when the owner wants to resubscribe.

---

## 5. Operator TODO checklist

- [ ] **Generate the Android release keystore** and create `android/key.properties` per
      `app/README.md`. Back up the keystore + passwords somewhere safe and private — this cannot be
      regenerated if lost, and losing it blocks all future updates to a live Play listing.
- [ ] **Regenerate the launcher icon** from a clean vector before store submission — the current
      master (`app/assets/logo/icon_master.png`) is visibly upscaled at the 1024 px size Play Store
      listings require (`IMPROVEMENTS.md` §3). Do this after the blue-vs-teal brand decision, since
      the icon bakes in the chosen brand color.
- [ ] **Prepare Play Console listing assets**: feature graphic, phone/tablet screenshots, short and
      full descriptions, content rating questionnaire, and the regenerated launcher icon above.
- [ ] **Complete the Play Data Safety form** using §2 of this document as the source — data
      categories collected, purpose, and the in-app deletion flow (`DELETE /auth/account`).
- [ ] **Confirm the support mailbox** (`hello@stayna.app`) is live and monitored before listing —
      Play Console requires a working support contact, and `IMPROVEMENTS.md` currently flags this as
      unconfirmed.
- [ ] **Configure the internal-track CI job's secrets** — `.github/workflows/play-internal.yml` is
      already wired (`IMPROVEMENTS.md` §5); once the keystore above exists, add these repo secrets
      (Settings → Secrets and variables → Actions) and the workflow starts producing versioned,
      signed internal-track builds automatically on `workflow_dispatch` or a `v*` tag:
      `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
      `ANDROID_KEY_PASSWORD` (required), plus optionally `PROD_API_BASE_URL` and
      `PLAY_SERVICE_ACCOUNT_JSON` (see §1 above for what each does).
