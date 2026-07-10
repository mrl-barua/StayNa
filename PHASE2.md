# Phase 2 — Pro Power Features

> **Historical document (superseded).** Written 2026-06-15; the product has moved on — see [`IMPROVEMENTS.md`](./IMPROVEMENTS.md) and the code for current behavior. Known drift:
>
> - The SOA spec (§1) shipped as written — `GET /tenancies/:id/soa` and `…/soa.pdf` are live in `backend/src/statements/`.
> - "Reporting — not yet specced" and "Ordering — not yet specced" are stale: both were specced in `PHASE3.md` and shipped (Ordering 3.1 `984a5ed`; arrears aging `a231b72` + PDF/CSV export `5b00da3`).
> - Open item "Admin-web SOA — deferred" is resolved: the admin console has a tenant-SOA viewer for support (`64b42ef`; `admin/components/tenancy-soa-dialog.tsx`).

Date: 2026-06-15. Companion to [`PHASE1.md`](./PHASE1.md) and [`DESIGN.md`](./DESIGN.md) (read those first). Phase 1 built the tier scaffolding (`FREE`/`STANDARD`/`PRO`); Phase 2 adds the **Pro-only** power features that gate on it.

Phase 2 has three independent subsystems, each specced and built on its own:

1. **Statement of Account (SOA) + PDF export** — *specced below; built first.*
2. **Reporting** — owner analytics. *Not yet specced.*
3. **Ordering** (food / water / wifi) — owner-enabled transactional catalog. *Not yet specced.*

Everything inherits the project defaults: ₱ (PHP), Asia/Manila for dates, soft-delete (money history is never destroyed), one Flutter app for owner + tenant, NestJS + Prisma + Postgres, admin Next.js web, and the UI/UX rules in DESIGN.md / `design-system/MASTER.md`.

---

## 1. Statement of Account (SOA)

A **formal, bank-statement-style ledger** for a single tenancy: opening balance, every charge and every settled payment over a chosen period in date order, a running balance, and a closing balance — exportable as a PDF. Produced from a grilling interview; each decision below was explicitly agreed.

### Decisions

| Area | Decision |
|---|---|
| Shape | **Ledger over a date range.** Opening balance → dated charges/payments with a running balance → closing balance. Reconciles fully; handles partial payments and carried-over arrears naturally. |
| Audience | **Both owner and tenant.** The owner generates/exports for any of their tenancies; the tenant exports their own. Access is self/owner-scoped. |
| PDF generation | **Server-side** (backend). One implementation, identical output across surfaces, single source of truth on the money math. Rendered with **`pdfmake`** (declarative tables, pure JS — no headless browser). |
| Delivery | **On-demand, not stored.** The endpoint generates and streams the PDF per request. Because money history is soft-deleted (never destroyed), regenerating a given range always yields the same statement, so nothing is persisted. |
| Pro-gating | **Gate on the owner's tier.** The owner of the tenancy's house must be `PRO`. A non-Pro owner is blocked (`403`) and shown the existing upsell / "Request upgrade". A tenant can export only if **their** owner is `PRO`. Admin may always access (support). |
| Period | **Selectable range; defaults to move-in → today.** Opening balance is computed from history before `from` (zero when `from` = move-in), so the doc supports both full-history and bounded statements (e.g. "Jan–Jun 2026"). |

### Ledger semantics

`buildStatement(tenancyId, from, to)`:

- **Opening balance** = Σ charges with `dueDate < from` − Σ **accepted** payments with `decidedAt < from`. Zero when `from` = move-in.
- **Entries in `[from, to]`** (inclusive): each **bill** (`RENT` / `GUEST` / `EXTRA`) is a **debit** dated by its **`dueDate`**; each **`ACCEPTED`** payment is a **credit** dated by its **`decidedAt`**. Sorted by date, debits before credits on the same date. Each row carries the **running balance**.
- **Closing balance** = opening + Σ charges − Σ accepted payments.
- **Memos (informational; NOT in the running balance):** current **deposit held** and **advance held**, plus a note of any **`PENDING`** payment submissions in range ("₱X across N payment(s) awaiting review") so in-flight money is visible.
- **`REJECTED` payments are excluded** entirely.
- All amounts are `Decimal` arithmetic (never float); ₱ formatting and Manila dates at the presentation edge.

### Data model

**No schema changes.** The SOA is derived entirely from existing `Tenancy`, `Bill`, and `PaymentSubmission` rows. Nothing is persisted.

### Backend (new `statements/` module)

| Unit | Responsibility |
|---|---|
| `StatementsService` | Pure ledger computation (`buildStatement`) returning a `StatementData` object. Isolated, unit-tested, no HTTP/PDF concerns. |
| `StatementsController` | Two endpoints below; access-scoping + Pro-gate. |
| `soa-pdf.ts` | Renders `StatementData` → PDF buffer via `pdfmake`. |

**Endpoints** (default `from` = tenancy `moveIn`, `to` = today Manila; validate `from ≤ to`):

- `GET /tenancies/:id/soa?from=&to=` → JSON `StatementData` (powers the in-app statement view).
- `GET /tenancies/:id/soa.pdf?from=&to=` → streamed `application/pdf` (Content-Disposition attachment).

**Access & gate:**

- Owner path: the tenancy's `room.house.ownerId` must match the requester. Tenant path: the tenancy's `userId` must match the requester.
- Both require the **owner-of-tenancy** tier to be `PRO`, else `403 ForbiddenException` with an upsell message. Admin bypasses the gate.

### PDF layout

Header (StayNa mark + house name/address) · account block (tenant name, room, owner, period, generated-at) · ledger table `Date · Description · Charges · Payments · Balance` (opening-balance row → running balance per row → totals row) · footer memos (deposit/advance held, pending-in-review note) · ₱ amounts, Manila dates, page numbers.

### Surfaces

| Surface | Gets |
|---|---|
| **Flutter — owner** | Tenancy detail → "Statement of Account" → date-range picker + ledger list + **Export PDF** (open/share). Non-Pro → upsell. |
| **Flutter — tenant** | From the bills screen → same statement screen for their own tenancy; gated on the owner's tier. |
| **Admin web** | **Out of scope for v1** — SOA is an owner/tenant feature. (Flagged for later if support needs it.) |

In-app statement view consumes the JSON endpoint; **Export PDF** hits the `.pdf` endpoint and opens/shares the file. Date-range picker defaults to move-in → today.

### Testing

- **Ledger math (unit):** opening-balance computation; running balance across mixed charge types; partial payments; `PENDING`/`REJECTED` excluded; empty range; `from` = move-in → opening 0; closing-balance reconciliation.
- **Access scope:** owner not owning the tenancy → `404`; tenant not theirs → `404`.
- **Pro-gate:** non-Pro owner → `403`; tenant whose owner is non-Pro → `403`; admin allowed.
- **PDF builder:** smoke test — produces a non-empty buffer containing key strings (tenant name, totals).

### Dependencies

Add `pdfmake` (+ `@types/pdfmake`) to the backend.

---

## Open items

- **Admin-web SOA** — deferred; revisit if support needs to pull a tenant's statement.
- **Stored/issued statements** — current design is on-demand; a numbered, persisted "issued statement" audit trail (and emailing) is a later option if formality requires it.
- **Reporting** and **Ordering** subsystems — to be specced when tackled (each its own spec → plan → build cycle).

## Out of scope (this spec)

Stored/numbered statement history · emailing statements · admin-web SOA · Reporting · Ordering · any schema change.
