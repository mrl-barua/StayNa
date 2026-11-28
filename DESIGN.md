# Boarding House Management System — Design Decisions

Date: 2026-06-12. Produced from a design interview; each decision below was explicitly agreed.

## Product scope

- **Audience** *(updated 2026-06-22 — supersedes the original single-owner framing)*: A **multi-owner SaaS**. Many owners, each provisioned by a super-admin and each managing their own boarding houses under a subscription tier (FREE / STANDARD / PRO — see `PHASE1.md`). Within an account, an owner may still run multiple houses, and that owner's tenants join *their* rooms by invitation only — so it remains a private per-owner management tool, not a marketplace. Self-serve owner signup and an online payment gateway stay out of scope (owners are admin-provisioned; tier payment is offline / admin-tracked) — deferred to Phase 4 (`ASSESSMENT.md` §4).
- **Platform:** Single Flutter app (phone + tablet) for both roles. After login, the JWT role routes to a tenant shell or an owner shell; shared widgets reused across both.
- **Backend:** NestJS + PostgreSQL.

## Decisions

| Area | Decision |
|---|---|
| Onboarding | Owner creates tenant record (name, room, move-in); app generates a short invite code; tenant registers with email/password + code and is linked to their room. |
| Auth | Email + password, bcrypt, short-lived JWT access token + refresh token. Phone number is profile data, not a credential. Forgot-password via email. |
| Room model | Room has a capacity (1–N); tenants are assigned to rooms, each with their own rent. Occupancy = assigned tenants vs capacity. Covers private rooms and bed-spacing with one model. |
| Tenant visibility | Tenant sees full detail of their own room (items, rent, capacity) plus a vacancy list of other rooms showing only availability + price. Owner sees everything. |
| Room items | Simple inventory: name, quantity, optional condition note + photo, owner-managed, tenant-viewable. Move-in/move-out condition snapshots deferred to a later phase (schema should allow layering them on). |
| Reports | Structured tickets: category (maintenance, neighbor/noise, billing, other), description, optional photos, status lifecycle (open → in progress → resolved), comment thread. No free-form chat in v1. |
| Report privacy | Tickets visible only to the filing tenant and the owner. No "reported tenant" field, no notification to anyone accused — owner resolves neighbor issues offline. |
| Billing | Tenancy stores monthly rent + due day; cron auto-generates the rent bill each cycle. Owner adds one-off charges (electricity, water, penalties) manually. |
| Payments | Partial payments allowed: a bill has many payment submissions, each with proof photo + amount, individually accepted/rejected by owner. Rejection requires a reason shown to the tenant. Bill status derives from approved total: unpaid → partial → paid; overdue past due date. |
| Notifications | **In-app only for v1** (notifications screen backed by Postgres). Cron creates due-date reminders (before / on / overdue) and event notifications (payment decided, ticket updated, new proof submitted). ⚠️ Known limitation: reminders only land when the app is opened. FCM push is the planned phase-2 upgrade — keep the notifications table push-ready (type, payload, read_at). |
| File storage | Server disk volume; NestJS serves images behind auth-checked endpoints. Payment proofs private by default. Backups are our responsibility. |
| Hosting | Single VPS (~$6/mo, DigitalOcean/Hetzner) running Docker Compose: NestJS + Postgres + Caddy (HTTPS). Nightly pg_dump + uploads backup to cloud storage. |
| Tenant lifecycle | Tenancy stores deposit/advance amounts held (payable via the normal bill flow). Move-out = archive tenancy: room slot frees, history kept, deposit settled offline with a note field. No refund computation in v1. |
| Flutter stack | Riverpod (with codegen) for state/DI, go_router for the role-based shells. |
| Backend data layer | Prisma (schema-first, generated types, first-class migrations) via a thin PrismaService. |

## UI/UX design rules

*(Rewritten 2026-11-28 — the "Masigla" design system replaces the Instagram-style flat system that
this section described since 2026-06-12. `design-system/MASTER.md` is the applied ruleset: tokens,
type scale, components and the widget that implements each. This section records the decisions.)*

1. **Always reference the `ui-ux-pro-max` skill** before any UI work, and follow its priority order
   (accessibility → touch targets → performance → style → layout → typography/colour → animation).
2. **One design system across the app, the admin console and the marketing site — Masigla:**
   - **Cards on a toned ground.** Screens sit on a warm grey ground (`#F1F1EF`; dark `#0E0E10`) and
     content sits in white radius-28 cards. Depth is a one-step change in tone (ground → surface →
     sunk). No gradients, glows, blur, card borders, divider lines between rows, or shadows. The
     floating tab bar carries the only shadow. *(Supersedes "flat, content-first minimalism" with
     thin dividers.)*
   - **Three shapes only:** pill (buttons, chips, inputs; 56 tall for main actions, 44 minimum for
     any tap target), card (radius 28; 20 for a block nested in a card), circle (icon buttons 48,
     avatars 44 or 72).
   - **One accent, `#0762EB`** *(was `#0095F6`)*: the primary action, the active tab icon, the focus
     edge, the unread dot. One accent button per screen; the second action is an ink pill, the rest
     are surface pills. Text on the accent is chosen by contrast (dark theme uses `#4C9BFF` with ink
     text, because white on it is only 2.8:1).
   - **Butter `#FFD84D` is a second brand colour, for money owed only:** a full butter field behind
     any amount still owed (the bill ticket, the overdue tile). Once nothing is owed the field is
     not butter.
   - **Status is a word in a chip.** Paid, partial, overdue, neutral and info are fixed
     foreground-on-background pairs; colour only backs the word up.
   - **Two bundled typefaces:** Bricolage Grotesque 700 for amounts, screen titles, card titles and
     names; DM Sans 400/500/600 for everything else. Sentence case everywhere — no all-caps or
     letter-spaced labels. Standalone money amounts use the display face (it has tabular figures;
     DM Sans does not, and it has no ₱ glyph — a bundled one-glyph fallback covers it).
     *(Supersedes "single font family".)*
   - **Bottom tab navigation is still the single root structure:** five tabs per role shell, deeper
     screens push onto the tab's stack, no drawers. The bar is an ink pill floating 20 above the
     safe area, 60 tall; the active tab is a white pill with an accent icon and its label, the
     others are icon-only **with mandatory tooltips and semantic labels**. Beside it sits a separate
     ink circle holding the current screen's add action (`ShellAddAction`) — there are no floating
     action buttons, and a screen with no add action shows no circle. The morph timing (250ms out /
     175ms in, instant under reduced motion) is unchanged.
   - **Create and edit flows are full-screen** on the root navigator (no tab bar), with a close or
     back circle and the primary button pinned 28 above the bottom. Route paths are unchanged.
   - **Swipe actions on owner list rows** stay: right reveals Edit, left reveals the destructive
     action, which always lands in a confirm dialog. Per-row trash icons are gone. Swipes remain
     shortcuts only: every swiped action is also reachable without swiping (tapping the row opens
     its edit screen, which carries the delete button).
   - **Owner theming:** presets (Default, Japanese, Forest, Sunset) are accents only; a custom
     accent overrides the preset's. Ground, ink, butter and status colours are the same in every
     preset and for the owner's tenants.
   - **Consistent patterns throughout:** hero card for a screen's headline number, list rows that
     start with an avatar or with nothing (no icons in tinted squares), bottom sheets on the ground
     colour over a flat scrim, pull-to-refresh on lists, skeleton placeholders while loading, empty
     states as a display-size title plus one sentence and at most one button.
   - **No raw hex, sizes or font names in screen files.** Colours come from `context.colors`,
     spacing and sizes from `app/lib/core/theme/app_spacing.dart`, text styles from the theme.
   - **Formats:** dates read "Nov 29, 2026"; negative money reads "−₱680.00".
   - **Logo:** a door in a room (ink square, butter door); wordmark "StayNa" in Bricolage Grotesque
     700 at −4% tracking.
3. **Admin console:** white sidebar with pill nav items (ink for the active page), a 44px display
   title per page, number tiles in one wrapping row with butter on the tile that needs action,
   tables in radius-28 cards (tables may keep 1px row lines), 480-wide dialogs. Below `lg` the
   sidebar stacks above the content *(replaces the navigation drawer)*.
4. **Marketing site:** plain header, display-face headlines of at most two lines, one accent button
   per section, app fragments built from the system's components in place of phone mockups, a
   butter section and an ink section for the request-access form, Pro pricing on ink, a butter
   footer with a very large wordmark. Light theme only.
5. Any deviation from this system must be recorded in this file first — consistency beats novelty.

Known gaps, deliberately not built (they need API fields that do not exist yet): a "left to pay"
total on tenant home and bills (no totals endpoint; the bills list is paginated) and "% collected"
on the owner dashboard (no billed-this-month figure).

## Assumed defaults (not interviewed — flag if wrong)

- REST API documented with OpenAPI/Swagger (no GraphQL).
- Monorepo: `/backend` (NestJS) and `/app` (Flutter) in this folder, one git repo.
- English UI; currency ₱ (PHP); timezone Asia/Manila for due dates and cron.
- Online-required app (no offline sync); images compressed client-side before upload.
- Archive/soft-delete for tenants, rooms, and bills — money history is never hard-deleted.

## Toolchain pins (constraints from this machine; updated 2026-07-05)

- **Flutter 3.44.0 / Dart 3.12** (upgraded 2026-07-05): the local SDK now matches the CI pin
  in `.github/workflows/ci.yml` (`flutter-version: 3.44.0`). The original 3.32.8 / Dart 3.8.1
  pin is retired — keep local and CI on the same version when either moves.
- **Prisma 6.x** (not 7): Prisma 7 requires Node ≥20.19; installed Node is 20.15.1.
- **Riverpod 2.6.x** (not 3): originally forced by Dart 3.8; the Dart constraint is gone after
  the Flutter upgrade, but the app still targets 2.6.x — a Riverpod 3 migration is its own task.
- Local dev ports: Postgres on host **5433**, API on **3001** (5432/3000 are occupied by
  other projects' containers: gymos-postgres, gadify-backend).
- `ui-ux-pro-max` skill's search scripts/data are broken symlinks on this machine; apply
  the ruleset from its SKILL.md directly (done — see design-system/MASTER.md).

## Draft data model

- **User** — id, role (`owner` | `tenant`), email, password_hash, name, phone
- **BoardingHouse** — owner_id, name, address
- **Room** — house_id, name, capacity, monthly_rate (default for new tenancies), notes
- **RoomItem** — room_id, name, quantity, condition_note?, photo_path?
- **Tenancy** — user_id?, room_id, monthly_rent, due_day, move_in, move_out?, deposit_held, advance_held, status (`invited` | `active` | `archived`), moveout_note?
- **InviteCode** — code, tenancy_id, expires_at, used_at?
- **Bill** — tenancy_id, type (`rent` | `extra`), description, amount, due_date, period?, created_by
- **PaymentSubmission** — bill_id, amount, proof_image_path, status (`pending` | `accepted` | `rejected`), reject_reason?, decided_at?
- **Ticket** — tenancy_id, category, title, description, status, photos
- **TicketComment** — ticket_id, author_id, body
- **Notification** — user_id, type, payload (jsonb), read_at?

Cron jobs: monthly rent generation, overdue marking, reminder notification creation.
