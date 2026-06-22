# Phase 3 — Pro Differentiators

Date: 2026-06-22. Companion to [`PHASE1.md`](./PHASE1.md), [`PHASE2.md`](./PHASE2.md), and [`DESIGN.md`](./DESIGN.md) (read those first). Phases 0–2 are complete; Phase 3 delivers the **Pro-only** power features that justify the paid tier beyond "unlimited scale." Roadmap context is [`ASSESSMENT.md`](./ASSESSMENT.md) §4 (Phase 3).

Phase 3 has independent subsystems, each specced and built on its own:

1. **Ordering** (food / water / wifi) — owner-enabled transactional catalog. *Specced below; built first (Phase 3.1).* This fulfills the Ordering subsystem deferred in [`PHASE2.md`](./PHASE2.md) §3 (the last untouched Phase-2-vision subsystem; `ASSESSMENT.md` A2).
2. **Reporting depth** (3.2) — exportable reports, occupancy/revenue trends, arrears aging, per-house P&L. *Not yet specced.*
3. **Full over-cap self-service** (3.3) and **ID-document capture / KYC** (3.4) — *not yet specced.*

Everything inherits the project defaults: ₱ (PHP), Asia/Manila for dates, money is `Decimal` end-to-end (never float), soft-delete (money history is never destroyed), one Flutter app for owner + tenant, NestJS + Prisma + Postgres, admin Next.js web, and the UI/UX rules in `DESIGN.md` / `design-system/MASTER.md`.

---

## 1. Ordering (Phase 3.1)

An **owner-enabled, per-house transactional catalog**: a PRO owner lists items they sell (water, food, load/wifi), a tenant orders one or more of them, the owner confirms, and the order becomes a normal **bill** the tenant settles through the existing payment-proof flow. Produced from a grilling interview; each decision below was explicitly agreed.

### Decisions

| Area | Decision |
|---|---|
| Core shape | **One-off catalog orders**, billed through the **existing** bill → payment-proof → owner-accept flow. No recurring/subscription items and no stock counts in v1 (see Out of scope). |
| Lifecycle | **Owner confirms first.** A tenant's order is a request until the owner confirms it; only on confirmation is money committed (a bill is created). The owner is never billed-but-unable-to-deliver. |
| Catalog scope | **Per-house.** Each boarding house has its own catalog; price/availability realistically differ by location (different kitchen, water supplier, wifi plan). |
| Order composition | **Multi-item.** One order holds one or more line items (item × quantity); the order total sums the lines → exactly **one bill per order**. |
| Order → money | **A new `ORDER` `BillType` + an `orderId` link on `Bill`.** Order charges are first-class in the ledger/SOA and reporting, and reuse the entire payment-proof / accept / reject-with-reason / void machinery. (Alternatives considered: reuse `EXTRA` — rejected, makes order charges indistinguishable from manual charges; a parallel payment state on orders — rejected, duplicates the money path.) |
| Pro-gating | **Gate on the owner's tier.** Two actions require the house owner to be `PRO`: **enabling** ordering on a house, and a tenant **placing** a new order; a non-PRO owner sees the existing upsell / "Request upgrade." Admin **API** access to ordering is **deferred to a later phase along with admin-web ordering (out of scope v1)**; admins support via admin-web using the existing bills drill-down. On downgrade, ordering hides and tenants can no longer place orders, but existing orders and their bills **persist** — and the owner may still **resolve** in-flight orders (confirm / decline / fulfill / cancel) regardless of current tier, so nothing is stranded. (Order-management actions are therefore not hard-gated; only enable + place are.) |
| Enablement | **Per-house toggle** (`House.orderingEnabled`). A PRO owner explicitly switches ordering on for a house; only then do that house's tenants see the catalog. |
| Fulfillment | **Independent of payment.** The owner marks an order `FULFILLED` (delivered) whenever they choose — before or after the tenant pays the bill. Payment status lives on the linked bill. |
| Money integrity | Order-line **snapshots** the item `name` and `unitPrice` at order time, so later catalog edits / soft-deletes never mutate historical orders. All arithmetic is `Decimal`; ₱ formatting and Manila dates at the presentation edge. |

### Order state machine

```
PENDING ──owner declines──▶ DECLINED            (no bill created)
   │  └──tenant cancels────▶ CANCELLED           (no bill created)
   │ owner confirms
   ▼
CONFIRMED ──── bill created (ORDER type, linked) ────▶ tenant pays via proof flow
   │  └──owner cancels──▶ CANCELLED + linked bill VOIDED (Phase 0.4 void)
   │ owner marks delivered (any time after CONFIRMED, independent of payment)
   ▼
FULFILLED
```

- `PENDING → CONFIRMED | DECLINED | CANCELLED` · `CONFIRMED → FULFILLED | CANCELLED` · terminal: `FULFILLED`, `DECLINED`, `CANCELLED`. Any other transition is rejected (`409`/`400`).
- **Confirm** computes the order total from the line snapshots, creates a `Bill` (`type = ORDER`, `amount = Σ lineTotal`, `dueDate = today` Manila, `orderId` set), and notifies the tenant.
- **Decline** carries an optional reason (shown to the tenant), creates no bill.
- **Cancel:** the tenant may cancel only while `PENDING`; the owner may cancel a `CONFIRMED` order, which **voids** the linked bill via the existing void path (the void reason references the cancellation). A bill with accepted payments follows the existing void rules.
- Partial payments, reject-with-reason, and overpayment clamping are inherited from the existing bill/payment system — Ordering adds no new money logic on the payment side.

### Data model (additive — no destructive change)

| Model | Fields |
|---|---|
| `House` (existing) | **+ `orderingEnabled Boolean @default(false)`** — the per-house toggle. |
| `CatalogItem` (new) | `id` · `houseId` (FK, indexed) · `name` · `price Decimal(10,2)` · `category String?` (free-text, optional) · `available Boolean @default(true)` (temporary hide) · `archivedAt DateTime?` (soft-delete; preserves order-line history) · `createdAt` · `updatedAt`. |
| `Order` (new) | `id` · `tenancyId` (FK, indexed) · `status OrderStatus @default(PENDING)` · `note String?` (tenant instructions, e.g. "no onions") · `declineReason String?` · `billId String? @unique` (set on confirm) · `createdAt` · `updatedAt`. |
| `OrderLine` (new) | `id` · `orderId` (FK, indexed) · `catalogItemId String?` (nullable — survives item soft-delete) · `nameSnapshot` · `unitPriceSnapshot Decimal(10,2)` · `quantity Int` · `lineTotal Decimal(10,2)`. |
| `Bill` (existing) | **+ `ORDER` to `BillType` enum** · **+ `orderId String? @unique`** (one bill per order; back-reference to `Order`). |
| `OrderStatus` (new enum) | `PENDING · CONFIRMED · FULFILLED · DECLINED · CANCELLED`. |

Migrations are additive (new tables, an additive enum value, two nullable columns + indexes). No existing column is altered or dropped.

### Backend (new `ordering/` module)

| Unit | Responsibility |
|---|---|
| `CatalogService` | Per-house catalog CRUD (create/edit/toggle `available`/archive), owner-scoped. |
| `OrdersService` | Order lifecycle (place / confirm / decline / fulfill / cancel), order-total `Decimal` math, bill creation on confirm (delegates to `BillsService`), bill void on owner-cancel, notification dispatch. The state-machine guard lives here. |
| `OrderingController` | The endpoints below; Pro-gate + ownership/tenancy access-scoping at the service layer (no IDOR — mirror the existing per-endpoint owner/tenant checks). |

**Owner endpoints** (house-owner-scoped; admin bypass). `PATCH …/ordering` to switch ordering **on** requires `PRO`; catalog management and order-resolution are owner-scoped but **not** hard-tier-gated, so a downgraded owner can still wind down (see Pro-gating):
- `PATCH /houses/:id/ordering` `{ enabled }` — toggle per-house ordering (enabling requires `PRO`).
- `POST /houses/:id/catalog` · `PATCH /catalog/:id` · `DELETE /catalog/:id` (archive) — catalog management.
- `GET /houses/:id/orders?status=` — owner order inbox.
- `POST /orders/:id/confirm` · `POST /orders/:id/decline` `{ reason? }` · `POST /orders/:id/fulfill`.

**Tenant endpoints** (require the tenant's owner to be `PRO` and the house `orderingEnabled`):
- `GET /tenancies/:id/catalog` — the enabled house's available items.
- `POST /tenancies/:id/orders` `{ lines: [{ catalogItemId, quantity }], note? }` — place an order (server re-reads each item's current `price`/`available` to build the snapshots; rejects unavailable/archived items).
- `GET /tenancies/:id/orders` — the tenant's orders + linked bill status.

**Shared:** `POST /orders/:id/cancel` is a **single endpoint authorized for both roles by relationship + state**: the owning **tenant** may cancel only while `PENDING`; the **house owner** may cancel while `PENDING` or `CONFIRMED` (the latter voids the linked bill). Any other caller → `403`; any other state → `409`.

Reuses `BillsService` (a new `createOrderBill(orderId, …)` path alongside `createExtra`) and `NotificationsService.create({ userId, type })`. Pro-gate reuses the `owner.tier === Tier.PRO` check pattern from `statements.service.ts`.

### Surfaces (Flutter — owner + tenant; IG-style per `DESIGN.md` / `design-system/MASTER.md`)

| Surface | Gets |
|---|---|
| **Flutter — owner** | House detail → **Ordering** toggle (non-PRO → existing upsell). **Catalog** screen: list / add / edit / archive items (name, ₱ price, category, available switch). **Orders** inbox: rows with status badge + PENDING count badge; confirm / decline / mark-fulfilled actions (destructive/ money actions land in a confirm dialog per `DESIGN.md`). |
| **Flutter — tenant** | When their house has ordering enabled, an **Order** entry → catalog browse → cart (item × qty + optional note) → place order → **My Orders** tracker: status badge per order; a **Pay** action on a `CONFIRMED` order that deep-links to the linked bill (existing submit-payment flow). |
| **Admin web** | **Out of scope for v1** — support already sees the resulting bills via the existing drill-down. |

Money shown with ₱ + tabular figures; order/bill status badges are color **+ icon + label** (never color alone), per `MASTER`.

### Notifications

- **Owner:** new order placed (`PENDING`). 
- **Tenant:** order `CONFIRMED` (with the bill + due date), `DECLINED` (with reason if given), `FULFILLED`.
- Add `ORDER_PLACED` / `ORDER_CONFIRMED` / `ORDER_DECLINED` / `ORDER_FULFILLED` to `NotificationType`. (In-app only, consistent with current delivery; push remains the Phase-1 bridge.)

### Testing

- **Order-total math (unit):** multi-line `Decimal` sums; quantity × unit price; no float drift.
- **State machine:** every legal transition; illegal transitions rejected; cancel-while-PENDING vs owner-cancel-while-CONFIRMED.
- **Order → bill:** confirm creates exactly one linked `ORDER` bill with the correct total; decline creates none; owner-cancel voids the linked bill.
- **Snapshot integrity:** editing or archiving a catalog item does not mutate an existing order's lines.
- **Pro-gate:** non-PRO owner **enabling** ordering → `403`; tenant **placing** an order whose owner isn't PRO → `403`; admin bypass. A downgraded owner can still **resolve** in-flight orders (confirm / decline / fulfill / cancel) but cannot enable ordering or receive new orders; existing orders/bills stay intact.
- **Access scope:** owner acting on another owner's house/order → `404`; tenant ordering against a house that isn't theirs or has ordering off → `403`/`404`; placing an order with an unavailable/archived item → rejected.
- Backend coverage floor maintained (currently 41/40/46/42).

### Dependencies

None new — reuses Prisma, NestJS, class-validator, the existing bills/payments/notifications modules, and the Flutter stack.

---

## Out of scope (this spec)

Recurring / subscription items (e.g. wifi billed monthly) — a deliberate fast-follow once one-off ordering is proven · stock / inventory counts · refund computation · delivery time-slots / scheduling · admin-web ordering UI · discounts / promotions · tenant-to-tenant ordering · any destructive schema change.

## Open items

- **Recurring add-ons** — the most likely fast-follow; the catalog/order model should not block layering a recurring item type + a monthly cron later (mirrors the rent-bills cron).
- **Reporting (3.2)** and **over-cap self-service (3.3)** / **KYC (3.4)** — each its own spec → plan → build cycle when tackled.
