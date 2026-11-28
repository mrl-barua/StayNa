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

> **Superseded 2026-11-28 — the "Masigla" design system.** The rules below describe the previous
> Instagram-style system and are being replaced phase by phase (see `PLAN.md`); this section is
> rewritten in full when the migration lands. Decisions already in force:
>
> - The accent changes from `#0095F6` to `#0762EB` (dark theme `#4C9BFF`, with ink text on it).
> - Butter `#FFD84D` is a second brand colour, used only as a field behind money still owed.
> - The flat list look is replaced by radius-28 cards on a toned ground (`#F1F1EF`). Depth is a
>   one-step change in tone; no borders, dividers, gradients, blur or shadows (the floating tab bar
>   is the one exception).
> - Two bundled faces replace the system font: Bricolage Grotesque 700 for amounts, titles and
>   names; DM Sans for everything else.
> - Owner presets (Default, Japanese, Forest, Sunset) are accents only. Ground, ink, butter and
>   status colours are the same in every preset; text on the accent is chosen by contrast.
> - Delete and edit stay as swipe actions; per-row trash icons go. Each such row keeps a non-swipe
>   path through its edit screen.

1. **Always reference the `ui-ux-pro-max` skill** before any UI work — designing screens, creating/refactoring widgets, choosing colors/typography/spacing, navigation, animation, or reviewing UI code. Query it with the Flutter stack and follow its priority order (accessibility → touch targets → performance → style → layout → typography/color → animation).
2. **Stick to ONE design architecture for the whole app — modeled on Instagram's:**
   - **Flat, content-first minimalism.** No mixing in glassmorphism, neumorphism, or skeuomorphic elements anywhere. Clean white surfaces (with a dark-mode counterpart), thin dividers, generous whitespace; photos (rooms, payment proofs) displayed edge-to-edge as the visual focus.
   - **Bottom tab navigation as the single root structure.** ~4–5 tabs per role shell (e.g. tenant: Home/feed, Bills, Tickets, Notifications, Profile; owner: Dashboard, Rooms, Payments, Tickets, Profile). Every screen lives under a tab; deeper screens push onto that tab's stack. No drawers, no hamburger menus.
   - **One accent color** for primary actions on an otherwise neutral (black/white/gray) palette; semantic colors only for status (paid/overdue, open/resolved).
   - **Consistent patterns throughout:** card/list rows like IG's feed items (avatar/thumbnail + title + meta + trailing action), bottom sheets for contextual actions, full-screen modals for creation flows (new ticket, submit payment), pull-to-refresh on lists, skeleton placeholders while loading.
   - **Swipe actions on owner list rows** (added 2026-06-13): swipe **right** reveals Edit (accent), swipe **left** reveals the row's destructive action (danger) — archive room / move out tenant / delete item. Reveal-buttons pattern (`flutter_slidable`), icon + label on every pane, full swipe triggers the same handler. Destructive actions always land in a confirm dialog — swipe replaces navigation, never deliberation. Every swipe action stays reachable through visible UI (sheets/menus); swipes are shortcuts only. Tenant lists have none in v1; the Notifications list will reuse the pattern for swipe-to-mark-read. Payments are deliberately excluded (money decisions require the review screen).
   - **Floating pill bottom nav ("GNav" morph, added 2026-06-13):** the bar floats (16dp side / 12dp bottom margins above safe area, stadium shape, `surface` fill + hairline `divider` border, no shadow) with content scrolling behind it (`extendBody`). The active tab expands into an accent-tinted pill (icon + 14/500 label); inactive tabs are icon-only **with mandatory tooltips + semantic labels** — recorded exception to "icon + label always" / the "icon-only nav" anti-pattern. Morph: 250ms ease-out-cubic in / 175ms ease-in out, label fades in the back half, instant under reduced motion; touch targets stay ≥48dp; pill label auto-shrinks instead of truncating. Scrollables under the shell add the ambient bottom inset (`navBarInset`) so rows never end hidden behind the bar. Badge-ready (`badgeCount` → danger bubble, 9+ cap) for the notifications phase.
   - **One icon set, one type scale** (single font family, weights for hierarchy — no decorative fonts), defined once in the app theme; no raw hex or ad-hoc text styles inside widgets.
3. Any deviation from this architecture must be recorded in this file first — consistency beats novelty.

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
