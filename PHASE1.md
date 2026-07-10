# Phase 1 — Tiers, Guest System & Profiles

> **Historical document (superseded).** Written 2026-06-15; the product has moved on — see [`IMPROVEMENTS.md`](./IMPROVEMENTS.md) and the code for current behavior. Tiers, guests, and profiles shipped essentially as specced; the drift is in what this doc defers or leaves open:
>
> - The "Deferred to Phase 2" list has all shipped: SOA (`GET /tenancies/:id/soa[.pdf]`, `backend/src/statements/`), Ordering (Phase 3.1, `984a5ed`), and reporting (arrears aging `a231b72` + export `5b00da3`).
> - §2's over-cap "choose active" design (prompt on next login, default keep-most-tenanted) was superseded by the shipped Phase 3.3 model: voluntary inline lock/unlock toggles, vacant-only locking, cap-gated unlock — no login prompt, no auto-default (`PHASE3.md` §4; `eb1ff83`, `3e02fe6`).
> - Open item "Request upgrade mechanism" is resolved: the `UpgradeRequest` table + admin queue shipped (`116b93a`, `d3e944e`).
> - Open item "DESIGN.md update" is done: the single-owner framing was rewritten (`968fe45`; `DESIGN.md` rewritten again 2026-06-22).

Date: 2026-06-15. Produced from a grilling interview; each decision below was explicitly agreed. Companion to [`DESIGN.md`](./DESIGN.md) (the architecture source of truth) — read that first.

## Scope

This phase adds three things to the existing product:

1. **Subscription tiers** (Free / Standard / Pro) with usage caps and feature differentiation.
2. **Guest system** — extra occupants beyond a room's tenants, billed per guest.
3. **Profiles** — boarder profile fields + self-service Edit Profile.

**Deferred to Phase 2** (Pro-only, each its own subsystem): Ordering (food/water/wifi), Reporting, and the formal Statement-of-Account / PDF export. The tier scaffolding built here is what those will gate on.

### Relationship to DESIGN.md

`DESIGN.md` describes a **single-owner** private tool. The product has since moved to **multi-owner, admin-provisioned** (the `ADMIN` role + `/admin/owners` endpoints). This phase formalizes that: an admin provisions owners and assigns each a paid tier. The `DESIGN.md` "single account / not a multi-owner SaaS" framing is **superseded** — see [Open items](#open-items) for the doc update.

Everything here inherits DESIGN.md's defaults: ₱ (PHP), Asia/Manila for cron/due dates, **soft-delete — money history is never hard-deleted**, one Flutter app for owner+tenant, NestJS + Prisma + Postgres, and the UI/UX rules (IG-style flat minimalism, floating pill nav; consult `ui-ux-pro-max` before any UI work).

---

## 1. Subscription Tiers

| Tier | Price/mo | Houses | Rooms/house | Features |
|---|---|---|---|---|
| **Free** | ₱0 | 1 | 5 | billing, tickets, inventory |
| **Standard** | ₱99 | 5 | ∞ | (same) |
| **Pro** | ₱299 | ∞ | ∞ | (same) + *Phase 2:* Ordering, Reporting, SOA export |

**Core principle: existing features are table-stakes and are never gated.** Billing, ticketing/chat, and inventory already work for every owner; removing them would make Free unusable and break current users. Tiers differentiate on **scale now**, and on **new power features later** (Phase 2). Pro's launch value is *unlimited houses/rooms*.

| Area | Decision |
|---|---|
| Provisioning | **Admin-assigned.** No owner self-signup (owners are already admin-created). A newly created owner starts on **Free**; the admin bumps the tier after payment clears. |
| Payment | **Offline** (GCash / bank transfer), tracked by the admin. **No payment gateway, no in-app payment, no trials, no proration, no dunning, no webhooks.** |
| Storage | `User.tier` (enum `FREE` \| `STANDARD` \| `PRO`) + `User.tierPaidThru` (date, nullable) on the owner record. No separate Subscription table. |
| Overdue handling | Admin dashboard flags owners whose `tierPaidThru < today`. **No auto-downgrade** — a human decides to downgrade or suspend. |
| Non-payment lever | The existing **account suspension** (`User.active = false`, already blocks login + kills refresh tokens) is the all-or-nothing lever. Tiers stay purely about growth. |
| Owner upgrade path | Owner cannot self-upgrade. The app shows current tier + usage and an **upsell**; a **"Request upgrade"** action notifies the admin (see [Open items](#open-items) for mechanism). |

---

## 2. Cap Enforcement

When an account's usage exceeds its tier allowance — from a **downgrade** or a future edge — the overflow is **locked, never deleted**.

| Area | Decision |
|---|---|
| Breach behavior | **Lock excess read-only.** Houses/rooms above the cap are parked in a locked state. Existing data is never deleted. |
| What "locked" means | **Owner management is frozen; the money pipeline keeps running.** See the table below. |
| Which lock | **Owner picks** which houses (and which rooms, at the room level) stay active, up to the cap. Prompted on next login after a downgrade. **Default if they don't choose: keep the most-tenanted active.** Re-pickable anytime while over cap. |
| Launch migration | **Grandfather to fit** — each existing owner is placed on the smallest tier that *covers their current usage*, at no charge. **Zero day-one lockouts.** The admin converts them to paying afterward. |
| Counting | Only **active** (non-archived, non-locked) houses/rooms count toward a cap. Archived (`archivedAt`) and locked items don't consume a slot. |

**Invariant:** `active (unlocked, unarchived) houses ≤ tier.houseCap` and per house `active rooms ≤ tier.roomCap`. To unlock one item while still over cap, another must be locked first — or the tier upgraded.

### What a locked house/room restricts

| Action | Locked? |
|---|---|
| Add room / add tenant / edit rent / create new extra bill | ❌ blocked |
| **Monthly rent cron generates bills** | ✅ runs |
| **Tenant sees bills + submits payment proof** | ✅ works |
| **Owner accepts / rejects payments** | ✅ works |
| **Tickets (file, comment, resolve)** | ✅ works |
| **Move-out + deposit settlement** (reduces usage) | ✅ allowed |
| **Archive a room** (reduces usage) | ✅ allowed |

> Rationale: locking must never cost an owner rent they're owed or punish tenants who had no say in the owner's payment lapse. The pressure is "you can't grow," not "your rent collection broke."

---

## 3. Guest System

A **guest** is an occupant beyond a room's tenants — e.g. a tenant's live-in partner or relative.

| Area | Decision |
|---|---|
| Data shape | **Lightweight record tied to a specific tenancy.** Fields: name + optional photo. **No login, no own rent, no own bills.** Not a `Tenancy`. |
| Identity | Name + optional photo only. **No address/ID fields for guests** in v1. |
| Capacity | **Guests count toward `Room.capacity`.** `tenants + guests ≤ capacity`; adding a guest is blocked when the room is physically full. (Extend the existing capacity check in `tenancies.service.ts` to also count active guests.) |
| Who manages | The **owner** adds/removes guests (they control anything that creates a charge). A tenant self-declare flow is a later add. |
| Who pays | **Owner charges the tenant.** The fee appears on the **host tenant's** bill. StayNa takes nothing — money flows tenant → owner. |
| Rate | Per-room rate, defaulting from a house-level default. Each guest snapshots its fee at add-time (rate changes don't retroactively alter existing guests unless edited). |
| Cadence | **Recurring monthly while present** — rides the existing rent cron. Remove the guest → fee stops next cycle. |
| Bill presentation | A **separate `GUEST`-type bill per tenancy per period** (not folded into rent), `amount = Σ active guests' fees`, description enumerating guest names — for transparency. Period-deduped like `RENT`. |

---

## 4. Profiles

| Area | Decision |
|---|---|
| Boarder profile fields | Profile picture, name, phone, **permanent address**, **ID type + ID number**. |
| ID credentials | **Structured fields only** (`idType` + `idNumber` as text). **No document image** — lighter PII footprint. |
| Self-service edit | **Minimal:** owner and tenant may self-edit **photo, name, phone** only. |
| Owner-managed fields | **Permanent address + ID fields are entered by the owner** (often collected on paper at move-in). The owner can edit their own tenants' profiles. |
| Email | **Admin-only to change** (it's the login credential — self-edit risks lockouts/duplicates). |
| Required? | All new fields **optional**; missing profile data **never blocks** rent, payments, or any core flow. |
| Privacy | `idNumber` (and address) visible to **the tenant's owner + admin only** — never to other tenants. |
| Storage | Profile picture via existing `UploadsService` (new `avatars/` subdir, same auth-checked serving). |

---

## Data model changes

Additions/edits to `backend/prisma/schema.prisma` (camelCase, matching the live schema):

```
enum Tier { FREE STANDARD PRO }

model User {
  // + tier             Tier      @default(FREE)   // owners only; tenants ignore
  // + tierPaidThru     DateTime?                  // admin-set, offline payment
  // + avatarPath       String?
  // + permanentAddress String?                    // boarder profile
  // + idType           String?
  // + idNumber         String?
}

model BoardingHouse {
  // + lockedAt         DateTime?                  // over-cap park; null = active
  // + defaultGuestFee  Decimal?                   // house-level guest rate default
}

model Room {
  // + lockedAt         DateTime?                  // over-cap park; null = active
  // + guestFee         Decimal?                   // overrides house default
  //   capacity now counts tenants + active guests
}

model Guest {                                       // NEW
  id          String    @id @default(uuid())
  tenancyId   String
  tenancy     Tenancy   @relation(...)
  name        String
  photoPath   String?
  feeAmount   Decimal                              // snapshot at add-time
  addedAt     DateTime  @default(now())
  removedAt   DateTime?                            // soft-delete stops billing
  @@index([tenancyId])
}

enum BillType { RENT EXTRA GUEST }                  // + GUEST
// Bill.type widened; GUEST bills period-deduped like RENT via @@unique([tenancyId, type, period])
```

Optional (flagged): `TierChangeLog` (audit of admin tier changes) and an `UpgradeRequest` row for the owner "Request upgrade" action — see Open items.

### Enforcement points (backend)

- **Caps:** checked on `houses.create` (house cap) and `rooms.create` (room cap per house), reading the active (unlocked, unarchived) counts against `User.tier`.
- **Lock guards:** owner-write endpoints (`rooms.create`, `tenancies.create`, rent/bill edits) reject when the target house/room has `lockedAt != null`. The money-pipeline endpoints (payments accept/reject, ticket flow, move-out, archive) are exempt.
- **Guest capacity:** extend the occupant count in `tenancies.service.ts` to include active guests.
- **Guest billing:** the rent cron also generates the monthly `GUEST` bill per tenancy with active guests.

---

## Surfaces

| Surface | Gets |
|---|---|
| **Admin web** (Next.js `/admin`) | Set tier · set `tierPaidThru` · overdue dashboard · downgrade · suspend · (list upgrade requests) |
| **Flutter — owner** | Tier + usage view · upsell + "Request upgrade" · lock/choose-active flow · guest management (add/remove, set rate) · edit own profile · edit tenants' address/ID |
| **Flutter — tenant** | Edit own profile (photo/name/phone) · see guest fees on bills |

UI follows DESIGN.md's rules (IG-flat, floating pill nav, swipe actions on owner rows, confirm dialogs for destructive actions). New creation flows (add guest, choose-active) are full-screen modals; the choose-active prompt fires on login when over cap.

---

## Carried assumptions (flag if wrong)

- Owners operate via the **Flutter app**; only the **admin** uses the web app. Owners cannot self-upgrade — the app surfaces usage + a request-upgrade action that pings the admin.
- **Archived** (soft-deleted) rooms/houses don't count toward caps; only active ones do.
- Guests carry **name + optional photo only** (no address/ID).
- The guest fee posts as **its own monthly `GUEST` bill line**, separate from rent.
- Tier fields live on the owner's `User` row (no Subscription table); a tier-change audit log is optional.

---

## Open items

- **"Request upgrade" mechanism:** lightweight `UpgradeRequest` table the admin dashboard lists, vs. a notification to admin users (admins currently receive no notifications). Recommend a small `UpgradeRequest { ownerId, requestedTier, note?, status, createdAt }`.
- **DESIGN.md update:** revise the "single owner / not a multi-owner SaaS" scope line to reflect the admin-provisioned multi-owner + tiers model.
- **Guest fee bill mechanics:** confirm `GUEST` bill type + period dedup (vs. a line on the RENT bill — rejected for transparency, but noting the tradeoff).
- **Choose-active UX:** exact screen for picking which houses/rooms stay active when over cap.
- **Migration script:** sizes each existing owner to the smallest covering tier on launch.

---

## Out of scope (Phase 2)

Ordering (food/water/wifi, owner-enabled) · Reporting · Statement-of-Account / PDF export · tenant self-declare guests · ID document images / KYC verification · in-app payment / self-signup.
