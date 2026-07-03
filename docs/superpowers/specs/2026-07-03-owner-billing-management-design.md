# Owner Billing Management — Design

**Date:** 2026-07-03
**Scope:** Flutter app only (`app/`). Zero backend changes.

## Problem

The backend exposes a complete owner billing surface that the app never calls:

| Endpoint                    | Purpose                         | Backend evidence                           |
| --------------------------- | ------------------------------- | ------------------------------------------ |
| `POST /tenancies/:id/bills` | Add one-off charge (EXTRA bill) | `backend/src/bills/bills.controller.ts:21` |
| `GET /tenancies/:id/bills`  | Per-tenancy bill history        | `backend/src/bills/bills.controller.ts:32` |
| `POST /bills/:id/void`      | Void a bill (correction path)   | `backend/src/bills/bills.controller.ts:65` |

All three are smoke-tested (`backend/smoke-billing.mjs`). Today an owner cannot bill a
utility/damage charge or correct a mistaken bill from the app at all.

## Decisions (made during brainstorming)

1. **Entry point:** add-charge lives on `TenantDetailScreen` only. No tenant picker, no
   FAB on `OwnerBillsScreen`.
2. **History presentation:** a Bills section on `TenantDetailScreen` shows the 5 most
   recent bills with a "Show all (N)" in-place expander. No new list screen.
3. **Void rules:** any non-voided bill can be voided (matches backend). The confirm
   dialog requires a reason and warns contextually when accepted or pending payments
   exist.
4. **Architecture:** extend the `bills` feature as the single billing data source
   (Approach A). Avoids splitting bill parsing across features — the dead
   `ProfilesRepository.updateTenantProfile` duplicate is the cautionary precedent.

## Backend contract (existing, for reference)

- `CreateExtraBillDto`: `description` (non-empty string), `amount` (positive number,
  max 2 decimal places), `dueDate` (ISO date string). Creates a `BillType.EXTRA` bill.
  Rejects archived tenancies (409) and locked rooms (subscription guard).
- `VoidBillDto`: `reason` (non-empty string; shown to the tenant). Void filters the
  bill out of all ledger/list/SOA reads, auto-rejects PENDING payment submissions
  (with tenant notifications), retains rows for audit, and 409s on re-void.
- `GET /tenancies/:id/bills` returns the same bill shape as `/bills/me` (bill +
  payments + derived `status`/`approvedTotal`/`pendingTotal`), newest due date first,
  excluding voided bills. The existing `Bill.fromJson` parses it unchanged.

## Design

### 1. Data layer (`app/lib/features/bills/`)

`BillsRepository` gains three methods:

```dart
Future<List<Bill>> tenancyBills(String tenancyId);          // GET  /tenancies/$id/bills
Future<Bill> createCharge(String tenancyId, {              // POST /tenancies/$id/bills
  required String description,
  required double amount,
  required DateTime dueDate,                               // sent as 'YYYY-MM-DD'
});
Future<void> voidBill(String billId, {required String reason}); // POST /bills/$id/void
```

`bills_providers.dart` gains `tenancyBillsProvider(tenancyId)` — a family provider in
the same style as `billDetailProvider`, regenerated with build_runner.

Cache invalidation:

- After **createCharge**: `tenancyBillsProvider(tenancyId)`, `ownerBillsProvider`,
  `dashboardSummaryProvider`.
- After **voidBill**: the above plus `billDetailProvider(billId)` and
  `pendingPaymentsProvider` (`features/payments/application/payments_providers.dart`)
  — void auto-rejects pending submissions, so the owner's payments queue changes.

### 2. TenantDetailScreen — Bills section + AddChargeScreen

- New `_BillsSection` between the Guests and Statement sections, following the
  screen's existing section pattern (`_GuestsSection`, `_SectionError`, `_Hint`).
  - Header row: "Bills" title + **Add charge** button.
  - Body: 5 most recent bills as rows — description, type label, amount, due date,
    status chip (reuse `bills/presentation/widgets/badges.dart`).
  - "Show all (N)" expands the full list in place.
  - Empty state: hint text. Error state: `_SectionError` with retry.
  - Row tap → `context.push('/o/bills/bill/${bill.id}')` (existing owner route).
- New `AddChargeScreen`, a fullscreen-dialog route nested under the tenant detail
  route (same pattern as `GuestFormScreen`):
  - Fields: description (required), amount (required, positive, ≤ 2 decimals),
    due date via date picker (defaults to today).
  - On save: `createCharge` → pop → success SnackBar → invalidate.
  - Server-enforced rules (archived tenancy, locked room) surface as inline
    error text below the form (the `GuestFormScreen` convention); the client
    does not duplicate those rules.

### 3. BillDetailScreen — owner void action

- Constructor gains `canVoid` (default `false`); only the owner route
  `/o/bills/bill/:billId` passes `true` — mirroring the existing
  `canSubmitPayment: false` flag on that route (`app_router.dart:349`).
- App-bar "Void bill" action opens a confirm dialog:
  - Required reason text field (backend shows it to the tenant).
  - If `bill.approvedTotal > 0`: warn "this removes a paid bill from the tenant's
    ledger and statements".
  - If `bill.pendingTotal > 0`: note "pending payment submissions will be
    auto-rejected and the tenant notified".
- On success: invalidate providers (section 1), pop back, SnackBar confirmation.
  The bill 404s after voiding, so the screen must pop rather than refresh.
- 409 (already voided) and other server errors show the server message.

### 4. Error handling & verification

- Dio error handling follows the convention used by existing forms
  (`GuestFormScreen` / `SubmitPaymentScreen`): show the server's `message` when
  present, generic fallback otherwise.
- Verification steps:
  1. `dart run build_runner build --delete-conflicting-outputs`
  2. `flutter analyze`
  3. Manual smoke on the USB-attached device (per project CLAUDE.md: no emulators;
     `adb reverse tcp:3001 tcp:3001`,
     `--dart-define=API_BASE_URL=http://127.0.0.1:3001`):
     - Add a charge → appears in tenant detail, owner bills, and the tenant's
       `/t/bills`.
     - Void an unpaid bill → disappears from all lists; tenant SOA excludes it.
     - Void a bill with a pending submission → submission auto-rejected, tenant
       notified, owner payments queue clears.

## Out of scope

- Backend changes of any kind.
- Tenant picker / add-charge from `OwnerBillsScreen`.
- A dedicated per-tenancy bills screen.
- Editing bills (no backend endpoint exists).
- Surfacing voided bills in an "audit" view (backend filters them out of reads).
