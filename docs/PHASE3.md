# Phase 3 — Pro Differentiators

> **Historical document (implemented).** Written 2026-06-22 (§2–§4 appended through 2026-06-25); the specced work has since shipped — see [`IMPROVEMENTS.md`](./IMPROVEMENTS.md) and the code for current behavior. Known drift:
>
> - All four increments specced below are built: 3.1 Ordering (backend `984a5ed`, app `f06a345`), 3.2 increment 1 arrears aging (`a231b72`), 3.2 increment 2 export (`5b00da3`, `3ca1d39`), 3.3 lock/unlock (`eb1ff83`…`03f5bb1`).
> - The intro still lists 3.3 as "not yet specced" — §4 below *is* that spec (added 2026-06-25), and it has shipped; only 3.4 (KYC) remains unspecced.
> - "Push remains the Phase-1 bridge" is half-stale: backend FCM/email delivery exists (`d5b3b42`); the app still doesn't register tokens.
> - Remaining Phase-3 work (later 3.2 increments, ordering fast-follows, 3.4, over-cap extras) is tracked in `IMPROVEMENTS.md` §6.

Date: 2026-06-22. Companion to [`PHASE1.md`](./PHASE1.md), [`PHASE2.md`](./PHASE2.md), and [`DESIGN.md`](./DESIGN.md) (read those first). Phases 0–2 are complete; Phase 3 delivers the **Pro-only** power features that justify the paid tier beyond "unlimited scale." Roadmap context is [`ASSESSMENT.md`](./ASSESSMENT.md) §4 (Phase 3).

Phase 3 has independent subsystems, each specced and built on its own:

1. **Ordering** (food / water / wifi) — owner-enabled transactional catalog. *Specced below; built first (Phase 3.1).* This fulfills the Ordering subsystem deferred in [`PHASE2.md`](./PHASE2.md) §3 (the last untouched Phase-2-vision subsystem; `ASSESSMENT.md` A2).
2. **Reporting depth** (3.2) — exportable reports, occupancy/revenue trends, arrears aging, per-house P&L. *Increment 1 (Arrears Aging) specced below (§2); the rest deferred to later 3.2 increments.*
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
- **Reporting (3.2)** — increment 1 (Arrears Aging) is specced in §2 below; later increments (export, trends, P&L, tenant summaries) and **over-cap self-service (3.3)** / **KYC (3.4)** — each its own spec → plan → build cycle when tackled.

---

## 2. Reporting depth — Arrears Aging (Phase 3.2, increment 1)

Date: 2026-06-23. Produced from a grilling interview; each decision below was explicitly agreed. Phase 3.2 ("Reporting depth") is delivered in **increments**; this is increment 1. The existing **owner dashboard** (`GET /dashboard/summary`, PRO-gated) already shows at-a-glance owner-wide metrics — collected/outstanding revenue + 6-month trend, payment-review queue, a single overdue total, occupancy, active tenants, open tickets. This increment adds **depth the dashboard lacks**: an actionable **collections worklist** — *who* owes overdue money, *how aged*, drillable to the exact bills.

### Decisions

| Area | Decision |
|---|---|
| Wedge | **Arrears aging** (chosen over export, trends, and per-house P&L as the highest-value first increment). Note: a literal **P&L is impossible without an expense/cost model** (none exists; the schema tracks revenue only) — deferred. |
| Granularity | **House → tenant → bills** full drill-down: per-house aging totals, expand to each tenant's per-bucket amounts, drill to the specific overdue bills feeding each bucket. |
| Aging unit | Each **bill's remaining** (`amount − approvedTotal`, `Decimal`) is placed in a bucket by that bill's **days past due**. One tenant's debt spreads across buckets. |
| Buckets | **1–30 / 31–60 / 61–90 / 90+** days past due. **No "current" column** — bills not yet due are not arrears. |
| Inclusion | A bill counts when: `remaining > 0` **and** not **voided** **and** **past due** (`dueDate < today`, Asia/Manila). |
| Scope | **All bills under the owner's houses with remaining > 0, regardless of tenancy archive state** — a moved-out tenant who still owes is a prime collections target and MUST appear, flagged `movedOut`. (This intentionally diverges from the dashboard's non-archived scoping.) |
| Gating | **Owner-only, PRO-gated** (reuses the dashboard's `owner.tier === Tier.PRO` check). Non-PRO → `403`. |
| Export | **Out of scope this increment** (on-screen only). A later 3.2 increment adds CSV/PDF covering arrears + revenue together via one export path. |
| Tenant-facing | **No.** This is an owner collections tool; tenants already see their own debt via the SOA/bill flow. |

### Aging math (the money rules)

- `today` = Asia/Manila calendar date (reuse `manilaToday()` from `backend/src/bills/manila-date.ts`).
- `daysPastDue = today − bill.dueDate` in whole days; a bill is **arrears** only when `daysPastDue ≥ 1` and `remaining > 0` and `status ≠ VOID`.
- Bucket: `1–30 → b1_30`, `31–60 → b31_60`, `61–90 → b61_90`, `≥ 91 → b90`.
- All sums are `Prisma.Decimal` (mirror `dashboard.service.ts` / `statements.service.ts`: `ZERO`, `sum()`); `.toFixed(2)` only at the response edge. ₱ formatting and Manila dates at the presentation edge.
- Voided bills and not-yet-due bills never contribute. Partial payments reduce `remaining`; a fully-paid or over-paid bill (`remaining ≤ 0`) never appears.

### Data sources (no schema change)

Reuses existing models only — `Bill` (`amount`, `approvedTotal`/derivable, `dueDate`, `status`, `type`, `tenancyId`), `Tenancy` (+ archive state), `Room` → `BoardingHouse` (`ownerId`, `name`), `User` (tenant `name`). **No migration.** (Confirm at plan time how `remaining`/`approvedTotal` is obtained — mirror the dashboard's outstanding/overdue computation rather than re-deriving.)

### Backend (new `reports/` module)

A new `reports/` NestJS module (room for later 3.2 increments), `GET /reports/arrears` — PRO-gated, owner-scoped (no IDOR: scope every query by `house.ownerId`). Reuses `BillsService`/dashboard Decimal patterns; the PRO gate mirrors `dashboard.service.ts`.

Response shape (sorted: houses by total desc → tenants by total desc → bills oldest-first):

```jsonc
{
  "totals": { "byBucket": { "b1_30": "0.00", "b31_60": "0.00", "b61_90": "0.00", "b90": "0.00" }, "total": "0.00" },
  "houses": [
    { "houseId": "...", "houseName": "...",
      "totals": { "byBucket": { … }, "total": "…" },
      "tenants": [
        { "tenancyId": "...", "tenantName": "...", "movedOut": false,
          "totals": { "byBucket": { … }, "total": "…" },
          "bills": [
            { "billId": "...", "type": "RENT", "dueDate": "ISO",
              "daysPastDue": 45, "bucket": "b31_60", "remaining": "500.00" }
          ] } ] } ]
}
```

### Surface (Flutter — owner only)

New `features/reports/` (mirrors `features/bills`: repo + `@riverpod` provider + screen). **Entry point: make the dashboard's existing "overdue bills" card tappable** → `ArrearsAgingScreen` (discoverable, no new nav tab). Expandable house tiles → tenant tiles (per-bucket amounts, `movedOut` badge) → per-bill rows that **deep-link to the existing owner bill detail** (`/o/...bill/:billId`). Money via `formatPeso` with tabular figures; the `90+` bucket emphasized via `context.colors.danger` (color **+ label**, never color alone). `EmptyStateView`: "No arrears — everyone's paid up." Non-PRO owners never reach it (gated upstream like the dashboard).

### Testing

- **Backend service specs are the core:** bucket boundary math (28/30/31/60/61/90/91 days), partial-payment `remaining`, **voided-bill exclusion**, **not-yet-due exclusion**, **moved-out (archived) inclusion + `movedOut` flag**, a single tenant's bills **spanning multiple buckets**, owner-wide + per-house + per-tenant total roll-ups, **PRO-gate `403`**, **owner-scoping / no IDOR** (another owner's houses never appear). All `Decimal`, no float drift.
- **Flutter:** data-layer repo test (hand-rolled `FakeAdapter`) parsing the nested house→tenant→bills shape, incl. `movedOut` and bucket fields.
- Backend coverage floor (41/40/46/42) held.

### Out of scope (this increment)

Export (CSV/PDF) · revenue/occupancy **trends over time** · **per-house P&L** (needs an expense model) · tenant-facing summaries · any schema change · a dedicated "Reports" nav tab (entry is the dashboard overdue card).

---

## 3. Reporting depth — Arrears Export (Phase 3.2, increment 2)

Date: 2026-06-24. Produced from a grilling interview; each decision below was explicitly agreed. Phase 3.2 ("Reporting depth") is delivered in **increments**; this is increment 2, building directly on increment 1 (§2). It adds **PDF and CSV export** of the existing Arrears Aging report so an owner can hand a collections worklist to staff, file it, or open it in a spreadsheet. It establishes the reusable export path for the module; **revenue export is deferred** to a later increment (a revenue report does not yet exist — only dashboard metrics).

### Decisions

| Area | Decision |
|---|---|
| Wedge | **Export the arrears report only.** The arrears report (§2) is finished, real data; exporting it proves the export path on something concrete. A standalone **revenue report** does not exist (the dashboard computes collected/outstanding/6-month series but there is no report endpoint/shape/screen) → building + exporting revenue is its **own later 3.2 increment**, not this one. |
| Formats | **Both PDF and CSV.** The owner picks the format at export time. PDF = a printable collections worklist mirroring the house→tenant→bills hierarchy; CSV = flat tabular data for spreadsheet pivots. |
| Generation | **Backend generates both**, mirroring the existing SOA PDF (`GET /statements/:id/soa.pdf` → `StreamableFile`). Single source of truth; the export reuses `ReportsService.arrears(ownerId)` verbatim (same inclusion rules, buckets, sorting as the on-screen report) — no parallel logic, no client-side report rendering. |
| Data | **No new report data and no schema change.** Both renderers consume the exact `ArrearsReport` returned by `arrears()`. |
| Gating | **Owner-only, PRO-gated** — reuses `arrears()`'s existing `owner.tier === Tier.PRO` check (throws `ForbiddenException`). Owner-scoped, no IDOR (the report is already owner-scoped). |
| CSV shape | **Flat: one row per overdue bill.** Columns: `House, Tenant, MovedOut, BillType, DueDate, DaysPastDue, Bucket, Remaining`. `DueDate` as `YYYY-MM-DD` (date only, Manila), `MovedOut` as `true`/`false`, `Bucket` as the key (`b1_30`/`b31_60`/`b61_90`/`b90`), `Remaining` as the plain decimal string (no ₱, no thousands separators) for spreadsheet math; a null tenant name renders as empty. No interleaved subtotal rows (totals are derivable in a spreadsheet; flat is pivot-friendly and simpler to test). |
| PDF shape | Mirror `soa-pdf.ts` styling: report title + generated date (Manila), owner-wide bucket totals, then per **house** → per **tenant** (with a **"Moved out"** marker) → a **bills table** (Type · Due · Days past due · Bucket · Remaining). ₱ formatting + Manila dates at the presentation edge; the `90+` bucket emphasized by **label** (not color alone — PDF/print may be monochrome). |
| Empty case | If there are no arrears, still return a **valid** file — PDF with a "No arrears — everyone's paid up" line; CSV with the **header row only**. No special error path. (The app-bar action is additionally disabled when the loaded report is empty.) |
| Delivery (Flutter) | **System share sheet.** App downloads the file bytes, writes a temp file, opens the OS share sheet (email / Drive / Messenger / Save to Files) — identical mechanism for PDF and CSV. |
| Entry point | **Export action in the `ArrearsAgingScreen` app bar**, enabled only when the report has loaded with data. Tapping opens a small **format picker** (PDF / CSV) → progress → share sheet. No dashboard shortcut, no new nav tab. |

### Backend (extends the `reports/` module)

Two new endpoints on the existing `ReportsController`, each `@Roles(Role.OWNER)`, owner from `@CurrentUser()`, PRO-gated via the reused `arrears()` call:

- `GET /reports/arrears.pdf` → `Content-Type: application/pdf`, `Content-Disposition: attachment; filename="arrears-aging-YYYY-MM-DD.pdf"` (date = Manila today), body = `StreamableFile`.
- `GET /reports/arrears.csv` → `Content-Type: text/csv`, `…filename="arrears-aging-YYYY-MM-DD.csv"`.

Each handler calls `arrears(ownerId)` once, then delegates to a **pure renderer**:
- `backend/src/reports/reports-pdf.ts` — `renderArrearsPdf(report: ArrearsReport, generatedAt: Date): Promise<Buffer>` (pdfmake; already a dependency — mirror `statements/soa-pdf.ts`).
- `backend/src/reports/reports-csv.ts` — `renderArrearsCsv(report: ArrearsReport): string` (csv-stringify; **new dependency**).

Renderers are pure functions of `ArrearsReport` (no Prisma, no Nest) so they unit-test directly off fixtures.

### Surface (Flutter — owner only)

- `ReportsRepository` gains `Future<List<int>> arrearsPdf()` / `arrearsCsv()` — `dio.get('/reports/arrears.pdf'|'.csv', options: Options(responseType: ResponseType.bytes))`.
- `app/lib/core/utils/file_share.dart` — a small helper: write bytes to a temp file (`path_provider`, **new dep**) and open the share sheet (`share_plus`, **new dep**) via `Share.shareXFiles`.
- `ArrearsAgingScreen` app bar gains an **export icon**, enabled only when `data` is loaded and `!report.isEmpty`. Tap → format-picker bottom sheet (PDF / CSV) → brief progress → download → share sheet. Failures use the app's existing error/snackbar convention.

### Testing

- **Backend (core):** `renderArrearsCsv` — correct header; **one row per bill** across a multi-bucket, multi-house, moved-out fixture; ₱/decimal strings preserved; empty report → header row only. `renderArrearsPdf` — returns a non-empty `Buffer` for populated and empty reports (content-smoke, as the SOA PDF is tested). Backend coverage floor (41/40/46/42) held.
- **Flutter:** data-layer repo tests via `FakeAdapter` — `arrearsPdf()`/`arrearsCsv()` request the correct paths with `ResponseType.bytes` and return bytes. (The share helper and screen are not widget-tested, per app convention.)

### Dependencies

- **Backend:** add `csv-stringify`. (pdfmake already present.)
- **Flutter:** add `share_plus`, `path_provider`.

### Out of scope (this increment)

Revenue export / any revenue report · scheduled or emailed exports · XLSX/Excel · date-range or per-house filtering of the export · admin-web export · any schema change · client-side (in-app) report rendering.

---

## 4. Over-cap self-service — lock/unlock active units (Phase 3.3)

Date: 2026-06-25. Produced from a grilling interview; each decision below was explicitly agreed. This delivers **A3** (`ASSESSMENT.md`): the launch upsell promises *"lock others to stay within the cap,"* but `lockedAt` has been **read-only** since launch — no endpoint, no toggle UI. The schema (`BoardingHouse.lockedAt`, `Room.lockedAt`), cap enforcement (`assertCanAddHouse`/`assertCanAddRoom` count only unlocked items), write-guards (`assertHouseUnlocked`/`assertRoomUnlocked`), and the read-side (`getOwnerSubscription` → `overCap` + per-house `locked`/`activeRooms`) **already exist**. This increment fills the one gap — the **lock/unlock mutation** — plus the UI and honest copy. **No schema change.**

### Decisions

| Area | Decision |
|---|---|
| Model | **Voluntary toggle.** Over-cap stays **tolerated** (current behavior: caps block only *adding* past the limit; existing active items persist). The owner gets a per-house/room lock/unlock toggle — to lock units they aren't using (e.g. to free an add-slot, or tidy up after a downgrade). **No new blocking gate**, no forced reconciliation. The existing over-cap upsell card is the only nudge. |
| Granularity | **Houses and rooms.** Both levels get a toggle. Over-cap can occur at either level (too many active houses vs. `houseCap`; too many active rooms in a house vs. `roomCap`, e.g. FREE = 5/house). A locked house **cascades** — its rooms are already frozen by `assertRoomUnlocked` (which checks the parent house's `lockedAt`). |
| Lock rule | **Locked = vacant only.** Reject locking any house/room that has a **live tenancy** (status `ACTIVE` or `INVITED`; `ARCHIVED`/moved-out does not count). Locking a **house** is rejected if **any** of its rooms is occupied. This keeps "locked" meaning "parked/unused" and avoids the frozen-but-still-billed paradox (the rent cron and money pipeline are exempt from lock guards by design). Rejection → `409 Conflict` with a clear message ("Move out the tenant first, or lock a different unit."). If every unit is occupied and the owner is over-cap, the only path is upgrade — an intended business outcome. |
| Unlock rule | **Cap-gated.** Unlocking reactivates a unit (raises the active count), so it is allowed **only if the active count stays within cap** — reuses `canAddWithinCap` (unlock == "add an active item back"). A **room cannot be unlocked while its parent house is locked** (unlock the house first). Rejection → `403 Forbidden` ("Lock another unit or upgrade your plan first."). Preserves the invariant: the active footprint grows only by upgrading, never by toggling. |
| Surface | **Inline on the subscription dashboard.** The existing read-only USAGE list becomes interactive: each **house row** is expandable and carries a lock/unlock toggle; expanding reveals its **room sub-rows**, each with its own toggle. No new screen, no new nav — the controls live where the over-cap state and upsell already show. |
| Occupied indicator | Occupied houses/rooms render a **disabled toggle + an "Occupied" marker**, so the lock rule is legible *before* the owner taps. Driven by an `occupied` flag added to the subscription payload (no extra round-trip). |
| Add-ons | **(a) Honest upsell copy** — today's over-cap text claims items "are locked — upgrade to unlock," which is false (nothing locks them). Rewrite to the real flow: "You're over your *{tier}* limit. Lock unused units to fit, or upgrade." **(b) E2 (`options.last` crash) — GROUNDING CORRECTION: already fixed.** `request_upgrade_screen.dart:76` reads `widget.options.isEmpty ? null : widget.options.last` and `build()` (line 123) guards the empty case (`_selected!.label` is only reached in the non-empty branch). The audit's "top-tier upgrade-screen crash" no longer reproduces — **no E2 work in this increment.** |

### Aside — endpoint ownership & IDOR

The lock/unlock endpoints mutate a specific house/room by id, so each must verify the target **belongs to the requesting owner** (`house.ownerId === ownerId`; for a room, `room.house.ownerId === ownerId`) → `404 Not Found` if not (don't leak existence). This is the only new IDOR surface in the increment; `getOwnerSubscription` is already owner-scoped.

### Backend (extends the `subscription/` module — no new module)

Four new endpoints on the existing `SubscriptionController`, each `@Roles(Role.OWNER)`, owner from `@CurrentUser()`:

- `POST /subscription/houses/:houseId/lock` · `POST /subscription/houses/:houseId/unlock`
- `POST /subscription/rooms/:roomId/lock` · `POST /subscription/rooms/:roomId/unlock`

Each returns the **refreshed owner subscription snapshot** (same shape as `GET /subscription`) so the client updates from one response. New `SubscriptionService` methods, all ownership-checked (404) then rule-checked:

- `lockHouse(ownerId, houseId)` — 409 if any room has a live tenancy; else set `lockedAt = new Date()`.
- `lockRoom(ownerId, roomId)` — 409 if the room has a live tenancy; else set `lockedAt`.
- `unlockHouse(ownerId, houseId)` — 403 if `!canAddWithinCap(activeHouses, houseCap)`; else clear `lockedAt`.
- `unlockRoom(ownerId, roomId)` — 403 if the parent house is locked, **or** `!canAddWithinCap(activeRoomsInHouse, roomCap)`; else clear `lockedAt`.

"Active tenancy" = a `Tenancy` on the room with `status IN (ACTIVE, INVITED)`. "Active count" for the cap checks reuses the existing definitions (`lockedAt: null`, and for rooms also `archivedAt: null`).

**Extend `getOwnerSubscription`** payload (additive): each house in `usage.houses` gains `occupied: boolean` and `rooms: [{ id, name, locked, occupied }]`. `activeRooms` and existing fields are unchanged. The room list includes **all non-archived rooms** (locked and unlocked) so the UI can render and toggle them.

### Surface (Flutter — owner only, `subscription/` feature)

- **Models** (`subscription/domain/models.dart`): `HouseUsage` gains `occupied` + `rooms: List<RoomUsage>`; new `RoomUsage { id, name, locked, occupied }` with `fromJson`.
- **Repository** (`subscription_repository.dart`): `lockHouse/unlockHouse/lockRoom/unlockRoom(id)` → `POST` the matching path, parse the returned `Subscription`. Providers invalidate `subscriptionProvider` after a successful toggle.
- **Dashboard USAGE** (`subscription/presentation/dashboard_screen.dart`): `_HouseUsageRow` becomes expandable with a lock/unlock toggle and room sub-rows (each toggleable). Occupied units → disabled toggle + "Occupied" marker. A 409/403 response surfaces the server message via the app's existing snackbar convention; the row reflects the latest snapshot on success.
- **Copy:** rewrite the `_UpsellCard` over-cap text per the add-on decision.
- **E2 fix:** guard `request_upgrade_screen.dart:32` against an empty `upgradeOptions` list.

### Testing

- **Backend:** `subscription.service.spec` — for each method: happy path (sets/clears `lockedAt`) + every guard: lock-occupied → 409 (room-level and house-level via an occupied child room), unlock-over-cap → 403, unlock-room-under-locked-house → 403, non-owner target → 404. `tier-config` helpers already covered. Controller stays thin. Backend coverage floor (41/40/46/42) held.
- **Flutter:** data-layer repo tests via the hand-rolled `FakeAdapter` — each lock/unlock method posts the correct path and parses the returned snapshot; model test for nested `rooms`/`occupied` parsing (incl. missing-field defaults). (Screens are not widget-tested, per app convention.)

### Dependencies

None — no new backend or Flutter packages; no schema change.

### Out of scope (this increment)

Forced/blocking over-cap reconciliation · auto-locking on downgrade · locking occupied units (warn-and-allow) · bulk "lock all over-cap" action · admin-side lock management · payment gateway / self-signup (Phase 4) · KYC (3.4) · any schema change.
