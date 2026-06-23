# Ordering Subsystem — Flutter Surfaces Implementation Plan (Phase 3.1)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the Flutter owner + tenant surfaces for the Ordering subsystem specced in [`PHASE3.md`](../../../PHASE3.md) §1 ("Surfaces"), against the already-shipped backend endpoints — owner per-house ordering toggle, catalog management, and order inbox; tenant catalog browse, cart, place-order, and order tracker with a Pay deep-link to the linked bill.

**Architecture:** One new feature folder `lib/features/ordering/` following the established `application/ data/ domain/ presentation/` layering (mirrors `features/bills`). A single `OrderingRepository` (Dio) covers all owner + tenant endpoints; Riverpod `@riverpod` providers expose reads and a cart `StateNotifier`. Owner surfaces nest under the existing Rooms tab (house detail → Ordering); tenant surfaces nest under the existing Home tab (my room → Order). No new top-level nav tabs (the pill bar stays at 5 tabs per role). The tenant Pay action deep-links into the existing `/t/bills/bill/:billId` flow.

**Tech Stack:** Flutter, Riverpod (riverpod_annotation codegen), Dio, go_router. Hand-rolled `fromJson` models (no freezed). Money parsed via `parseDecimal` and displayed via `formatPeso`. Data-layer tests use the repo's hand-rolled `FakeAdapter` (no mockito).

## Global Constraints

- Money is parsed with `parseDecimal(json[...])` (accepts num or Prisma decimal string) and **never** stored/computed as a raw `double` from string concatenation; display via `formatPeso(num)` → `₱4,500.00`. (`lib/core/utils/formats.dart`)
- Status badges are **color + icon + label**, never color alone — reuse `StatusBadge` (`lib/core/widgets/status_badge.dart`) and semantic colors from `context.colors` (`success`/`warning`/`danger`/`accent`/`textSecondary`). (DESIGN.md / MASTER.md)
- Destructive / money actions (decline, cancel, archive, confirm-which-bills) go through an `AlertDialog` confirm, with the danger-colored action using `context.colors.danger`. (DESIGN.md)
- Riverpod: `@riverpod` codegen; providers auto-dispose by default. After editing any `*_providers.dart`, run codegen (Step in Task 3). Refresh with `ref.invalidate(...)`; `RefreshIndicator` uses `ref.refresh(provider.future)`.
- Errors surface via `apiErrorMessage(error)` (`lib/core/api/api_client.dart`) in `ErrorRetryView` / SnackBars — never raw exception text.
- Role routing: tenant routes are prefixed `/t/`, owner `/o/`; the router redirect (`lib/core/router/app_router.dart`) blocks cross-role access. Detail transitions use `bubbleRevealPage` (`lib/core/router/bubble_transition.dart`); modal forms use `MaterialPage(fullscreenDialog: true)`.
- Pro-gating is enforced server-side (403 with a message). The owner toggle surface shows the existing upgrade entry point when the owner is not PRO; the UI does not re-implement the gate, it handles the 403.
- Generated files (`*.g.dart`) are never hand-edited.
- Dart analyzer must stay clean: run `flutter analyze` (Task 9). Tests: `flutter test`.
- Run all `flutter` commands from `app/`.

---

## Backend contract (already shipped — do not modify backend)

All routes are authenticated (Bearer via `AuthInterceptor`). Roles enforced server-side.

**Owner (Role.OWNER):**
- `PATCH /houses/:houseId/ordering` body `{ "enabled": bool }` → `{ "orderingEnabled": bool }`. Enabling requires PRO (else 403).
- `GET /houses/:houseId/catalog` → `CatalogItem[]` (non-archived, all availability).
- `POST /houses/:houseId/catalog` body `{ name, price: string, category? }` → `CatalogItem`. (Requires PRO.)
- `PATCH /catalog/:itemId` body `{ name?, price?: string, category?, available? }` → `CatalogItem`.
- `DELETE /catalog/:itemId` → `{ "id": string }` (archive — soft delete).
- `GET /houses/:houseId/orders` → `Order[]` (newest first), each with `lines[]` and `bill: { id } | null`.
- `POST /orders/:id/confirm` → `Order` (creates the linked ORDER bill server-side).
- `POST /orders/:id/decline` body `{ reason? }` → `Order`.
- `POST /orders/:id/fulfill` → `Order`.

**Tenant (Role.TENANT):**
- `GET /tenancies/:tenancyId/catalog` → `CatalogItem[]` (available only). 403 if owner not PRO / ordering disabled.
- `POST /tenancies/:tenancyId/orders` body `{ lines: [{ catalogItemId, quantity }], note? }` → `Order` with `lines[]`.
- `GET /tenancies/:tenancyId/orders` → `Order[]` (newest first), each with `lines[]` and `bill: { id } | null`.

**Shared (Role.OWNER | Role.TENANT):**
- `POST /orders/:id/cancel` → `Order`. Tenant may cancel only while PENDING; owner may cancel PENDING or CONFIRMED (CONFIRMED voids the linked bill). Wrong state → 409; wrong caller → 403/404.

**Response shapes** (from the Nest services):

```jsonc
// CatalogItem
{ "id":"...", "houseId":"...", "name":"Bottled water",
  "price":"25.00", "category":"Drinks"|null, "available":true,
  "archivedAt":null, "createdAt":"ISO", "updatedAt":"ISO" }

// OrderLine (snapshots — survive catalog edits)
{ "id":"...", "orderId":"...", "catalogItemId":"..."|null,
  "nameSnapshot":"Bottled water", "unitPriceSnapshot":"25.00",
  "quantity":2, "lineTotal":"50.00" }

// Order
{ "id":"...", "tenancyId":"...", "status":"PENDING",
  "note":"no onions"|null, "declineReason":null,
  "billId":null, "createdAt":"ISO", "updatedAt":"ISO",
  "lines":[ /* OrderLine */ ],
  "bill": { "id":"..." } | null }
```

`OrderStatus` ∈ `PENDING · CONFIRMED · FULFILLED · DECLINED · CANCELLED`.

---

## Surface placement (decided)

- **Owner** — no new tab. On the existing **house detail** screen (`features/rooms/presentation/room_detail_screen.dart` / house section) add an **Ordering** section: a toggle row + (when enabled) two entries → **Catalog** screen and **Orders** inbox screen. Routes nest under the Rooms branch: `/o/rooms/house/:houseId/catalog` and `/o/rooms/house/:houseId/orders`. (If the house detail is a separate screen, mirror that path; Task 5 grounds the exact host screen first.)
- **Tenant** — no new tab. On the existing **home / my room** screen (`features/my_room/presentation`) add an **Order food & supplies** entry, shown only when the tenancy's house has ordering enabled. Routes nest under the Home branch: `/t/home/order` (catalog+cart) and `/t/home/orders` (tracker). The **Pay** action on a CONFIRMED order navigates to the existing `/t/bills/bill/:billId`.

---

## File Structure

- Create `app/lib/features/ordering/domain/models.dart` — `CatalogItem`, `Order`, `OrderLine`, `OrderStatus`.
- Create `app/lib/features/ordering/data/ordering_repository.dart` — `OrderingRepository` + `orderingRepositoryProvider`, all endpoints.
- Create `app/lib/features/ordering/application/ordering_providers.dart` (+ generated `.g.dart`) — read providers + `OrderCart` notifier.
- Create `app/lib/features/ordering/presentation/widgets/order_badges.dart` — `orderStatusBadge(...)`.
- Create `app/lib/features/ordering/presentation/owner_catalog_screen.dart` — list/add/edit/archive.
- Create `app/lib/features/ordering/presentation/catalog_item_form_screen.dart` — add/edit modal form.
- Create `app/lib/features/ordering/presentation/owner_orders_screen.dart` — owner inbox + confirm/decline/fulfill/cancel.
- Create `app/lib/features/ordering/presentation/tenant_catalog_screen.dart` — browse + add-to-cart + cart sheet + place.
- Create `app/lib/features/ordering/presentation/tenant_orders_screen.dart` — tracker + Pay deep-link + cancel.
- Modify `app/lib/features/bills/domain/models.dart` — add `BillType.order`.
- Modify `app/lib/core/router/app_router.dart` — register the 4 nested routes.
- Modify the owner house-detail host screen (rooms) — add the Ordering section.
- Modify the tenant home host screen (my_room) — add the Order entry (conditional on ordering enabled).
- Create tests under `app/test/features/ordering/` — `ordering_models_test.dart`, `ordering_repository_test.dart`.

---

### Task 1: Domain models + `BillType.order`

**Files:**
- Create: `app/lib/features/ordering/domain/models.dart`
- Modify: `app/lib/features/bills/domain/models.dart` (`BillType` enum)
- Test: `app/test/features/ordering/ordering_models_test.dart`

**Interfaces:**
- Produces: `enum OrderStatus { pending, confirmed, fulfilled, declined, cancelled }` with `static OrderStatus fromApi(String)`, `String get api`, `String get label`. `class CatalogItem` with `factory CatalogItem.fromJson(Map)` and fields `id, houseId, name, price (double), category (String?), available (bool)`. `class OrderLine` with fields `id, catalogItemId (String?), nameSnapshot, unitPriceSnapshot (double), quantity (int), lineTotal (double)`. `class Order` with `factory Order.fromJson(Map)` and fields `id, tenancyId, status (OrderStatus), note (String?), declineReason (String?), billId (String?), createdAt (DateTime), lines (List<OrderLine>), billIdFromBill (String?)`, plus computed `double get total` (sum of `lineTotal`) and `int get itemCount`.
- Consumes: `parseDecimal`, nothing from later tasks.

- [ ] **Step 1: Write the failing model test**

Create `app/test/features/ordering/ordering_models_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:stayna_app/features/ordering/domain/models.dart';

void main() {
  group('CatalogItem.fromJson', () {
    test('parses decimal price string exactly and optional category', () {
      final item = CatalogItem.fromJson({
        'id': 'c1',
        'houseId': 'h1',
        'name': 'Bottled water',
        'price': '25.50',
        'category': 'Drinks',
        'available': true,
        'archivedAt': null,
      });
      expect(item.id, 'c1');
      expect(item.name, 'Bottled water');
      expect(item.price, 25.50);
      expect(item.category, 'Drinks');
      expect(item.available, true);
    });

    test('tolerates missing/null category', () {
      final item = CatalogItem.fromJson({
        'id': 'c2', 'houseId': 'h1', 'name': 'Load',
        'price': '50', 'category': null, 'available': false,
      });
      expect(item.category, isNull);
      expect(item.available, false);
      expect(item.price, 50);
    });
  });

  group('Order.fromJson', () {
    test('parses status, lines, note and bill id; computes total exactly', () {
      final order = Order.fromJson({
        'id': 'o1',
        'tenancyId': 't1',
        'status': 'CONFIRMED',
        'note': 'no onions',
        'declineReason': null,
        'billId': 'b1',
        'createdAt': '2026-06-23T01:00:00.000Z',
        'lines': [
          {'id': 'l1', 'catalogItemId': 'c1', 'nameSnapshot': 'Water',
           'unitPriceSnapshot': '25.50', 'quantity': 2, 'lineTotal': '51.00'},
          {'id': 'l2', 'catalogItemId': null, 'nameSnapshot': 'Rice',
           'unitPriceSnapshot': '0.10', 'quantity': 2, 'lineTotal': '0.20'},
        ],
        'bill': {'id': 'b1'},
      });
      expect(order.status, OrderStatus.confirmed);
      expect(order.note, 'no onions');
      expect(order.lines.length, 2);
      expect(order.itemCount, 4);
      expect(order.total, 51.20); // 51.00 + 0.20, no float drift
      expect(order.linkedBillId, 'b1');
    });

    test('unknown status falls back to pending; null bill → no linkedBillId', () {
      final order = Order.fromJson({
        'id': 'o2', 'tenancyId': 't1', 'status': 'WAT',
        'createdAt': '2026-06-23T01:00:00.000Z', 'lines': [], 'bill': null,
      });
      expect(order.status, OrderStatus.pending);
      expect(order.linkedBillId, isNull);
      expect(order.total, 0);
    });
  });

  group('OrderStatus mapping', () {
    test('roundtrips api values and exposes labels', () {
      expect(OrderStatus.fromApi('FULFILLED'), OrderStatus.fulfilled);
      expect(OrderStatus.fulfilled.api, 'FULFILLED');
      expect(OrderStatus.declined.label, 'Declined');
    });
  });
}
```

- [ ] **Step 2: Run it to confirm it fails**

Run: `flutter test test/features/ordering/ordering_models_test.dart`
Expected: FAIL — `Target of URI doesn't exist: '.../ordering/domain/models.dart'`.

- [ ] **Step 3: Implement the models**

Create `app/lib/features/ordering/domain/models.dart`:

```dart
import '../../../core/utils/formats.dart';

/// Order lifecycle. Mirrors the backend `OrderStatus` enum.
enum OrderStatus {
  pending,
  confirmed,
  fulfilled,
  declined,
  cancelled;

  static OrderStatus fromApi(String value) => switch (value) {
        'CONFIRMED' => OrderStatus.confirmed,
        'FULFILLED' => OrderStatus.fulfilled,
        'DECLINED' => OrderStatus.declined,
        'CANCELLED' => OrderStatus.cancelled,
        _ => OrderStatus.pending,
      };

  String get api => switch (this) {
        OrderStatus.pending => 'PENDING',
        OrderStatus.confirmed => 'CONFIRMED',
        OrderStatus.fulfilled => 'FULFILLED',
        OrderStatus.declined => 'DECLINED',
        OrderStatus.cancelled => 'CANCELLED',
      };

  String get label => switch (this) {
        OrderStatus.pending => 'Pending',
        OrderStatus.confirmed => 'Confirmed',
        OrderStatus.fulfilled => 'Delivered',
        OrderStatus.declined => 'Declined',
        OrderStatus.cancelled => 'Cancelled',
      };

  /// Terminal states cannot be acted on further.
  bool get isTerminal =>
      this == OrderStatus.fulfilled ||
      this == OrderStatus.declined ||
      this == OrderStatus.cancelled;
}

/// A sellable item in a house's ordering catalog.
class CatalogItem {
  const CatalogItem({
    required this.id,
    required this.houseId,
    required this.name,
    required this.price,
    required this.available,
    this.category,
  });

  factory CatalogItem.fromJson(Map<String, dynamic> json) => CatalogItem(
        id: json['id'] as String,
        houseId: json['houseId'] as String,
        name: json['name'] as String,
        price: parseDecimal(json['price']),
        category: json['category'] as String?,
        available: json['available'] as bool? ?? true,
      );

  final String id;
  final String houseId;
  final String name;
  final double price;
  final String? category;
  final bool available;
}

/// One line of an order — name + unit price are snapshots taken at order time.
class OrderLine {
  const OrderLine({
    required this.id,
    required this.nameSnapshot,
    required this.unitPriceSnapshot,
    required this.quantity,
    required this.lineTotal,
    this.catalogItemId,
  });

  factory OrderLine.fromJson(Map<String, dynamic> json) => OrderLine(
        id: json['id'] as String,
        catalogItemId: json['catalogItemId'] as String?,
        nameSnapshot: json['nameSnapshot'] as String,
        unitPriceSnapshot: parseDecimal(json['unitPriceSnapshot']),
        quantity: json['quantity'] as int,
        lineTotal: parseDecimal(json['lineTotal']),
      );

  final String id;
  final String? catalogItemId;
  final String nameSnapshot;
  final double unitPriceSnapshot;
  final int quantity;
  final double lineTotal;
}

/// A tenant's order, with its line snapshots and (once confirmed) linked bill.
class Order {
  const Order({
    required this.id,
    required this.tenancyId,
    required this.status,
    required this.createdAt,
    required this.lines,
    this.note,
    this.declineReason,
    this.linkedBillId,
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    final bill = json['bill'] as Map<String, dynamic>?;
    return Order(
      id: json['id'] as String,
      tenancyId: json['tenancyId'] as String,
      status: OrderStatus.fromApi(json['status'] as String),
      note: json['note'] as String?,
      declineReason: json['declineReason'] as String?,
      // Prefer the included relation id; fall back to the scalar billId.
      linkedBillId: bill?['id'] as String? ?? json['billId'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      lines: [
        for (final l in (json['lines'] as List? ?? []))
          OrderLine.fromJson(l as Map<String, dynamic>),
      ],
    );
  }

  final String id;
  final String tenancyId;
  final OrderStatus status;
  final String? note;
  final String? declineReason;
  final String? linkedBillId;
  final DateTime createdAt;
  final List<OrderLine> lines;

  double get total =>
      lines.fold(0, (sum, l) => sum + l.lineTotal);
  int get itemCount => lines.fold(0, (sum, l) => sum + l.quantity);
}
```

- [ ] **Step 4: Add `BillType.order` to the bills model**

In `app/lib/features/bills/domain/models.dart`, extend the `BillType` enum so a linked ORDER bill renders correctly instead of falling through to `extra` ("Other charge"):

```dart
enum BillType {
  rent,
  guest,
  extra,
  order;

  static BillType fromApi(String value) => switch (value) {
        'RENT' => BillType.rent,
        'GUEST' => BillType.guest,
        'ORDER' => BillType.order,
        _ => BillType.extra,
      };

  /// Detail "Type" row.
  String get label => switch (this) {
        BillType.rent => 'Monthly rent',
        BillType.guest => 'Guest fee',
        BillType.order => 'Order',
        BillType.extra => 'Other charge',
      };

  /// Card / header subtitle.
  String get subtitle => switch (this) {
        BillType.rent => 'Rent bill',
        // ...keep existing cases; add:
        BillType.order => 'Order bill',
        BillType.guest => /* existing */ _existingGuestSubtitle,
        BillType.extra => /* existing */ _existingExtraSubtitle,
      };
}
```

Ground the exact existing `subtitle` (and any other `switch (this)` over `BillType`) in the file first and add the `BillType.order` arm to **every** non-exhaustive switch so the analyzer stays happy. (Dart requires all enum switches be exhaustive.)

- [ ] **Step 5: Run the model test — expect PASS**

Run: `flutter test test/features/ordering/ordering_models_test.dart`
Expected: PASS (all groups).

- [ ] **Step 6: Commit**

```bash
git add app/lib/features/ordering/domain/models.dart \
        app/lib/features/bills/domain/models.dart \
        app/test/features/ordering/ordering_models_test.dart
git commit -m "feat(app): ordering domain models + BillType.order"
```

---

### Task 2: `OrderingRepository`

**Files:**
- Create: `app/lib/features/ordering/data/ordering_repository.dart`
- Test: `app/test/features/ordering/ordering_repository_test.dart`

**Interfaces:**
- Consumes: `CatalogItem`, `Order` (Task 1); `dioProvider` (`lib/core/api/api_client.dart`).
- Produces: `orderingRepositoryProvider` (`Provider<OrderingRepository>`) and `class OrderingRepository` with:
  - `Future<List<CatalogItem>> ownerCatalog(String houseId)`
  - `Future<CatalogItem> createItem(String houseId, {required String name, required String price, String? category})`
  - `Future<CatalogItem> updateItem(String itemId, {String? name, String? price, String? category, bool? available})`
  - `Future<void> archiveItem(String itemId)`
  - `Future<List<Order>> ownerOrders(String houseId)`
  - `Future<Order> confirm(String orderId)`
  - `Future<Order> decline(String orderId, {String? reason})`
  - `Future<Order> fulfill(String orderId)`
  - `Future<List<CatalogItem>> tenantCatalog(String tenancyId)`
  - `Future<Order> placeOrder(String tenancyId, {required List<({String catalogItemId, int quantity})> lines, String? note})`
  - `Future<List<Order>> tenantOrders(String tenancyId)`
  - `Future<Order> cancel(String orderId)`

- [ ] **Step 1: Write the failing repository test**

Create `app/test/features/ordering/ordering_repository_test.dart` (uses the existing `test/helpers/fake_adapter.dart`):

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:stayna_app/features/ordering/data/ordering_repository.dart';
import 'package:stayna_app/features/ordering/domain/models.dart';
import '../../helpers/fake_adapter.dart';

void main() {
  late FakeAdapter adapter;
  late OrderingRepository repo;

  setUp(() {
    adapter = FakeAdapter();
    repo = OrderingRepository(dioWithAdapter(adapter));
  });

  Map<String, dynamic> orderJson({String status = 'PENDING', Object? bill}) => {
        'id': 'o1', 'tenancyId': 't1', 'status': status,
        'createdAt': '2026-06-23T01:00:00.000Z',
        'lines': [
          {'id': 'l1', 'catalogItemId': 'c1', 'nameSnapshot': 'Water',
           'unitPriceSnapshot': '25.00', 'quantity': 2, 'lineTotal': '50.00'},
        ],
        'bill': bill,
      };

  test('ownerCatalog GETs the house catalog', () async {
    adapter.on('GET', '/houses/h1/catalog', json: [
      {'id': 'c1', 'houseId': 'h1', 'name': 'Water', 'price': '25.00',
       'category': 'Drinks', 'available': true},
    ]);
    final items = await repo.ownerCatalog('h1');
    expect(adapter.lastRequest.path, '/houses/h1/catalog');
    expect(items.single.price, 25.0);
  });

  test('createItem POSTs name/price/category and parses result', () async {
    adapter.on('POST', '/houses/h1/catalog', json: {
      'id': 'c9', 'houseId': 'h1', 'name': 'Rice', 'price': '40.00',
      'category': 'Food', 'available': true,
    });
    final item = await repo.createItem('h1',
        name: 'Rice', price: '40.00', category: 'Food');
    expect(adapter.lastRequest.body, {
      'name': 'Rice', 'price': '40.00', 'category': 'Food',
    });
    expect(item.id, 'c9');
  });

  test('updateItem PATCHes only provided fields', () async {
    adapter.on('PATCH', '/catalog/c1', json: {
      'id': 'c1', 'houseId': 'h1', 'name': 'Water', 'price': '25.00',
      'category': null, 'available': false,
    });
    await repo.updateItem('c1', available: false);
    expect(adapter.lastRequest.body, {'available': false});
  });

  test('archiveItem DELETEs the item', () async {
    adapter.on('DELETE', '/catalog/c1', json: {'id': 'c1'});
    await repo.archiveItem('c1');
    expect(adapter.lastRequest.method, 'DELETE');
    expect(adapter.lastRequest.path, '/catalog/c1');
  });

  test('ownerOrders GETs house orders and maps linked bill id', () async {
    adapter.on('GET', '/houses/h1/orders',
        json: [orderJson(status: 'CONFIRMED', bill: {'id': 'b1'})]);
    final orders = await repo.ownerOrders('h1');
    expect(orders.single.status, OrderStatus.confirmed);
    expect(orders.single.linkedBillId, 'b1');
  });

  test('confirm/decline/fulfill POST to the right action paths', () async {
    adapter.on('POST', '/orders/o1/confirm', json: orderJson(status: 'CONFIRMED'));
    adapter.on('POST', '/orders/o1/decline', json: orderJson(status: 'DECLINED'));
    adapter.on('POST', '/orders/o1/fulfill', json: orderJson(status: 'FULFILLED'));

    expect((await repo.confirm('o1')).status, OrderStatus.confirmed);
    final declined = await repo.decline('o1', reason: 'out of stock');
    expect(adapter.lastRequest.body, {'reason': 'out of stock'});
    expect(declined.status, OrderStatus.declined);
    expect((await repo.fulfill('o1')).status, OrderStatus.fulfilled);
  });

  test('decline with no reason sends an empty body', () async {
    adapter.on('POST', '/orders/o1/decline', json: orderJson(status: 'DECLINED'));
    await repo.decline('o1');
    expect(adapter.lastRequest.body, <String, dynamic>{});
  });

  test('tenantCatalog GETs the tenancy catalog', () async {
    adapter.on('GET', '/tenancies/t1/catalog', json: []);
    await repo.tenantCatalog('t1');
    expect(adapter.lastRequest.path, '/tenancies/t1/catalog');
  });

  test('placeOrder POSTs lines + note', () async {
    adapter.on('POST', '/tenancies/t1/orders', json: orderJson());
    await repo.placeOrder('t1', lines: [
      (catalogItemId: 'c1', quantity: 2),
      (catalogItemId: 'c2', quantity: 1),
    ], note: 'no onions');
    expect(adapter.lastRequest.body, {
      'lines': [
        {'catalogItemId': 'c1', 'quantity': 2},
        {'catalogItemId': 'c2', 'quantity': 1},
      ],
      'note': 'no onions',
    });
  });

  test('placeOrder omits note when null', () async {
    adapter.on('POST', '/tenancies/t1/orders', json: orderJson());
    await repo.placeOrder('t1', lines: [(catalogItemId: 'c1', quantity: 1)]);
    expect((adapter.lastRequest.body as Map).containsKey('note'), false);
  });

  test('cancel POSTs to the shared cancel path', () async {
    adapter.on('POST', '/orders/o1/cancel', json: orderJson(status: 'CANCELLED'));
    expect((await repo.cancel('o1')).status, OrderStatus.cancelled);
  });
}
```

> Ground `fake_adapter.dart` first: confirm the exact API of `adapter.on(method, path, {json})`, `adapter.lastRequest` (`.method`, `.path`, `.body`, `.queryParameters`), and `dioWithAdapter(adapter)` — match the property names used in `test/features/bills/bills_repository_test.dart`. Adjust the assertions above if the helper names differ.

- [ ] **Step 2: Run it to confirm it fails**

Run: `flutter test test/features/ordering/ordering_repository_test.dart`
Expected: FAIL — repository URI doesn't exist.

- [ ] **Step 3: Implement the repository**

Create `app/lib/features/ordering/data/ordering_repository.dart`:

```dart
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/models.dart';

final orderingRepositoryProvider = Provider<OrderingRepository>(
  (ref) => OrderingRepository(ref.watch(dioProvider)),
);

class OrderingRepository {
  OrderingRepository(this._dio);
  final Dio _dio;

  // --- Owner: catalog ---
  Future<List<CatalogItem>> ownerCatalog(String houseId) async {
    final res = await _dio.get('/houses/$houseId/catalog');
    return [
      for (final j in res.data as List)
        CatalogItem.fromJson(j as Map<String, dynamic>),
    ];
  }

  Future<CatalogItem> createItem(
    String houseId, {
    required String name,
    required String price,
    String? category,
  }) async {
    final res = await _dio.post('/houses/$houseId/catalog', data: {
      'name': name,
      'price': price,
      if (category != null && category.isNotEmpty) 'category': category,
    });
    return CatalogItem.fromJson(res.data as Map<String, dynamic>);
  }

  Future<CatalogItem> updateItem(
    String itemId, {
    String? name,
    String? price,
    String? category,
    bool? available,
  }) async {
    final res = await _dio.patch('/catalog/$itemId', data: {
      if (name != null) 'name': name,
      if (price != null) 'price': price,
      if (category != null) 'category': category,
      if (available != null) 'available': available,
    });
    return CatalogItem.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> archiveItem(String itemId) async {
    await _dio.delete('/catalog/$itemId');
  }

  // --- Owner: orders ---
  Future<List<Order>> ownerOrders(String houseId) async {
    final res = await _dio.get('/houses/$houseId/orders');
    return [
      for (final j in res.data as List)
        Order.fromJson(j as Map<String, dynamic>),
    ];
  }

  Future<Order> confirm(String orderId) async {
    final res = await _dio.post('/orders/$orderId/confirm');
    return Order.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Order> decline(String orderId, {String? reason}) async {
    final res = await _dio.post('/orders/$orderId/decline', data: {
      if (reason != null && reason.isNotEmpty) 'reason': reason,
    });
    return Order.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Order> fulfill(String orderId) async {
    final res = await _dio.post('/orders/$orderId/fulfill');
    return Order.fromJson(res.data as Map<String, dynamic>);
  }

  // --- Tenant ---
  Future<List<CatalogItem>> tenantCatalog(String tenancyId) async {
    final res = await _dio.get('/tenancies/$tenancyId/catalog');
    return [
      for (final j in res.data as List)
        CatalogItem.fromJson(j as Map<String, dynamic>),
    ];
  }

  Future<Order> placeOrder(
    String tenancyId, {
    required List<({String catalogItemId, int quantity})> lines,
    String? note,
  }) async {
    final res = await _dio.post('/tenancies/$tenancyId/orders', data: {
      'lines': [
        for (final l in lines)
          {'catalogItemId': l.catalogItemId, 'quantity': l.quantity},
      ],
      if (note != null && note.isNotEmpty) 'note': note,
    });
    return Order.fromJson(res.data as Map<String, dynamic>);
  }

  Future<List<Order>> tenantOrders(String tenancyId) async {
    final res = await _dio.get('/tenancies/$tenancyId/orders');
    return [
      for (final j in res.data as List)
        Order.fromJson(j as Map<String, dynamic>),
    ];
  }

  // --- Shared ---
  Future<Order> cancel(String orderId) async {
    final res = await _dio.post('/orders/$orderId/cancel');
    return Order.fromJson(res.data as Map<String, dynamic>);
  }
}
```

- [ ] **Step 4: Run the repository test — expect PASS**

Run: `flutter test test/features/ordering/ordering_repository_test.dart`
Expected: PASS. (If the `decline`-with-no-reason test expects `{}` but the helper records the literal sent map, confirm Dio serializes the empty-map body as `{}` — it does; the conditional spread yields an empty map.)

- [ ] **Step 5: Commit**

```bash
git add app/lib/features/ordering/data/ordering_repository.dart \
        app/test/features/ordering/ordering_repository_test.dart
git commit -m "feat(app): OrderingRepository — owner+tenant ordering endpoints"
```

---

### Task 3: Providers + cart notifier

**Files:**
- Create: `app/lib/features/ordering/application/ordering_providers.dart`
- Create (generated): `app/lib/features/ordering/application/ordering_providers.g.dart` (via build_runner)

**Interfaces:**
- Consumes: `orderingRepositoryProvider`, `CatalogItem`, `Order` (Tasks 1–2).
- Produces:
  - `ownerCatalogProvider(String houseId)` → `Future<List<CatalogItem>>`
  - `ownerOrdersProvider(String houseId)` → `Future<List<Order>>`
  - `tenantCatalogProvider(String tenancyId)` → `Future<List<CatalogItem>>`
  - `tenantOrdersProvider(String tenancyId)` → `Future<List<Order>>`
  - `OrderCart` (`@riverpod class`) — `Map<CatalogItem, int>` (item→qty); methods `add(CatalogItem)`, `remove(CatalogItem)`, `setNote(String)`, `clear()`; getters `total`, `isEmpty`, `lines` (for the repo call). Keyed by tenancyId via `.family` so two tenancies don't share a cart.

- [ ] **Step 1: Write the providers file**

Create `app/lib/features/ordering/application/ordering_providers.dart`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/ordering_repository.dart';
import '../domain/models.dart';

part 'ordering_providers.g.dart';

@riverpod
Future<List<CatalogItem>> ownerCatalog(Ref ref, String houseId) {
  return ref.watch(orderingRepositoryProvider).ownerCatalog(houseId);
}

@riverpod
Future<List<Order>> ownerOrders(Ref ref, String houseId) {
  return ref.watch(orderingRepositoryProvider).ownerOrders(houseId);
}

@riverpod
Future<List<CatalogItem>> tenantCatalog(Ref ref, String tenancyId) {
  return ref.watch(orderingRepositoryProvider).tenantCatalog(tenancyId);
}

@riverpod
Future<List<Order>> tenantOrders(Ref ref, String tenancyId) {
  return ref.watch(orderingRepositoryProvider).tenantOrders(tenancyId);
}

/// Immutable cart state for one tenancy.
class CartState {
  const CartState({this.items = const {}, this.note = ''});
  final Map<CatalogItem, int> items; // item -> quantity
  final String note;

  double get total =>
      items.entries.fold(0, (sum, e) => sum + e.key.price * e.value);
  int get count => items.values.fold(0, (sum, q) => sum + q);
  bool get isEmpty => items.isEmpty;

  List<({String catalogItemId, int quantity})> get lines => [
        for (final e in items.entries)
          (catalogItemId: e.key.id, quantity: e.value),
      ];

  CartState copyWith({Map<CatalogItem, int>? items, String? note}) =>
      CartState(items: items ?? this.items, note: note ?? this.note);
}

@riverpod
class OrderCart extends _$OrderCart {
  @override
  CartState build(String tenancyId) => const CartState();

  void add(CatalogItem item) {
    final next = Map<CatalogItem, int>.from(state.items);
    next[item] = (next[item] ?? 0) + 1;
    state = state.copyWith(items: next);
  }

  void decrement(CatalogItem item) {
    final next = Map<CatalogItem, int>.from(state.items);
    final q = (next[item] ?? 0) - 1;
    if (q <= 0) {
      next.remove(item);
    } else {
      next[item] = q;
    }
    state = state.copyWith(items: next);
  }

  void setNote(String note) => state = state.copyWith(note: note);

  void clear() => state = const CartState();
}
```

- [ ] **Step 2: Run codegen**

Run: `dart run build_runner build --delete-conflicting-outputs`
Expected: generates `ordering_providers.g.dart`; no errors. (Confirm `build_runner` is the project's codegen command by checking how `bills_providers.g.dart` is produced — same command.)

- [ ] **Step 3: Verify it analyzes clean**

Run: `flutter analyze lib/features/ordering`
Expected: "No issues found!" for the new files.

- [ ] **Step 4: Commit**

```bash
git add app/lib/features/ordering/application/ordering_providers.dart \
        app/lib/features/ordering/application/ordering_providers.g.dart
git commit -m "feat(app): ordering providers + per-tenancy cart notifier"
```

---

### Task 4: Order status badge widget

**Files:**
- Create: `app/lib/features/ordering/presentation/widgets/order_badges.dart`

**Interfaces:**
- Consumes: `OrderStatus` (Task 1); `StatusBadge` (`lib/core/widgets/status_badge.dart`); `context.colors`.
- Produces: `StatusBadge orderStatusBadge(BuildContext context, OrderStatus status)`.

- [ ] **Step 1: Implement the badge mapper**

Create `app/lib/features/ordering/presentation/widgets/order_badges.dart`:

```dart
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/models.dart';

/// Color + icon + label per MASTER.md — never color alone.
StatusBadge orderStatusBadge(BuildContext context, OrderStatus status) {
  final colors = context.colors;
  return StatusBadge(
    label: status.label,
    color: switch (status) {
      OrderStatus.pending => colors.warning,
      OrderStatus.confirmed => colors.accent,
      OrderStatus.fulfilled => colors.success,
      OrderStatus.declined => colors.danger,
      OrderStatus.cancelled => colors.textSecondary,
    },
    icon: switch (status) {
      OrderStatus.pending => Icons.schedule,
      OrderStatus.confirmed => Icons.check_circle_outline,
      OrderStatus.fulfilled => Icons.local_shipping_outlined,
      OrderStatus.declined => Icons.cancel_outlined,
      OrderStatus.cancelled => Icons.block,
    },
  );
}
```

> Ground the exact `StatusBadge` constructor (`label`, `color`, `icon`) and the `context.colors` import path against `lib/features/bills/presentation/widgets/badges.dart` before finalizing.

- [ ] **Step 2: Analyze**

Run: `flutter analyze lib/features/ordering/presentation/widgets/order_badges.dart`
Expected: No issues.

- [ ] **Step 3: Commit**

```bash
git add app/lib/features/ordering/presentation/widgets/order_badges.dart
git commit -m "feat(app): order status badge (color+icon+label)"
```

---

### Task 5: Owner — house ordering toggle + Catalog screen

**Files:**
- Modify: the owner house-detail host screen under `app/lib/features/rooms/presentation/` (ground the exact file first — likely `room_detail_screen.dart` or a house section widget).
- Create: `app/lib/features/ordering/presentation/owner_catalog_screen.dart`
- Create: `app/lib/features/ordering/presentation/catalog_item_form_screen.dart`
- Modify: `app/lib/core/router/app_router.dart` (catalog route under the Rooms branch)

**Interfaces:**
- Consumes: `ownerCatalogProvider`, `orderingRepositoryProvider`, `CatalogItem`, `apiErrorMessage`, `formatPeso`, `StatusBadge`/`context.colors`.
- Produces: route `/o/rooms/house/:houseId/catalog` → `OwnerCatalogScreen(houseId)`; an Ordering section on house detail with a toggle calling `PATCH /houses/:id/ordering`.

- [ ] **Step 1: Ground the host screen**

Find where a single house's detail renders for the owner (search `rooms/presentation` for the house name/edit/settings section). Identify: how it reads house data (which provider), and the `orderingEnabled` field — confirm the rooms `House`/`RoomDetail` model exposes `orderingEnabled` (the backend returns it). **If the model does not yet parse `orderingEnabled`, add it** to the rooms `House` model `fromJson` (`bool orderingEnabled` default `false`) and to the relevant rooms provider's source — additive, mirrors Task 1's parsing. Note the provider name to invalidate after toggling.

- [ ] **Step 2: Add the Ordering section to house detail**

Insert a section (mirroring existing sections) on the owner house-detail screen:

```dart
// Inside the owner house-detail build, after existing house sections:
_OrderingSection(houseId: house.id, enabled: house.orderingEnabled),
```

Add the widget in the same file (private):

```dart
class _OrderingSection extends ConsumerStatefulWidget {
  const _OrderingSection({required this.houseId, required this.enabled});
  final String houseId;
  final bool enabled;

  @override
  ConsumerState<_OrderingSection> createState() => _OrderingSectionState();
}

class _OrderingSectionState extends ConsumerState<_OrderingSection> {
  bool _busy = false;

  Future<void> _toggle(bool value) async {
    setState(() => _busy = true);
    try {
      await ref.read(dioProvider).patch(
            '/houses/${widget.houseId}/ordering',
            data: {'enabled': value},
          );
      // Refresh the house provider so the toggle reflects server truth.
      ref.invalidate(/* the rooms house-detail provider, grounded in Step 1 */);
    } on DioException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(apiErrorMessage(e))), // 403 → Pro upsell text
      );
      // On the Pro 403, route the owner to the existing upgrade entry point:
      // context.push('/o/dashboard/upgrade');  // optional, see Step 1 of Task 9
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Ordering'),
        SwitchListTile(
          value: widget.enabled,
          onChanged: _busy ? null : _toggle,
          title: const Text('Enable ordering'),
          subtitle: Text(
            widget.enabled
                ? 'Tenants can browse this house’s catalog and place orders.'
                : 'Turn on to sell water, food, or load to this house’s tenants. (Pro)',
            style: TextStyle(color: colors.textSecondary),
          ),
        ),
        if (widget.enabled) ...[
          ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('Catalog'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                context.push('/o/rooms/house/${widget.houseId}/catalog'),
          ),
          ListTile(
            leading: const Icon(Icons.receipt_long_outlined),
            title: const Text('Orders'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                context.push('/o/rooms/house/${widget.houseId}/orders'),
          ),
        ],
      ],
    );
  }
}
```

Ensure imports: `dioProvider` + `apiErrorMessage` from `core/api/api_client.dart`, `SectionHeader` from `core/widgets/async_states.dart`, `context.colors` from `core/theme/app_colors.dart`, `go_router`.

- [ ] **Step 3: Build the Catalog screen**

Create `app/lib/features/ordering/presentation/owner_catalog_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../application/ordering_providers.dart';
import '../data/ordering_repository.dart';
import '../domain/models.dart';

class OwnerCatalogScreen extends ConsumerWidget {
  const OwnerCatalogScreen({required this.houseId, super.key});
  final String houseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(ownerCatalogProvider(houseId));
    return Scaffold(
      appBar: AppBar(title: const Text('Catalog')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(
          '/o/rooms/house/$houseId/catalog/new',
        ),
        icon: const Icon(Icons.add),
        label: const Text('Add item'),
      ),
      body: catalog.when(
        loading: () => const SkeletonList(rows: 4),
        error: (e, _) => ErrorRetryView(
          error: e,
          onRetry: () => ref.invalidate(ownerCatalogProvider(houseId)),
        ),
        data: (items) => items.isEmpty
            ? const EmptyStateView(
                icon: Icons.menu_book_outlined,
                title: 'No items yet',
                message: 'Add water, food, or load that tenants can order.',
              )
            : RefreshIndicator(
                onRefresh: () =>
                    ref.refresh(ownerCatalogProvider(houseId).future),
                child: ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) =>
                      _CatalogTile(houseId: houseId, item: items[i]),
                ),
              ),
      ),
    );
  }
}

class _CatalogTile extends ConsumerWidget {
  const _CatalogTile({required this.houseId, required this.item});
  final String houseId;
  final CatalogItem item;

  Future<void> _archive(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Archive item?'),
        content: Text(
            '“${item.name}” will be hidden from tenants. Existing orders keep their record.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
                foregroundColor: ctx.colors.danger),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(orderingRepositoryProvider).archiveItem(item.id);
      ref.invalidate(ownerCatalogProvider(houseId));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
  }

  Future<void> _toggleAvailable(WidgetRef ref, bool value) async {
    await ref
        .read(orderingRepositoryProvider)
        .updateItem(item.id, available: value);
    ref.invalidate(ownerCatalogProvider(houseId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    return ListTile(
      title: Text(item.name),
      subtitle: Text(
        [formatPeso(item.price), if (item.category != null) item.category!]
            .join('  ·  '),
        style: TextStyle(color: colors.textSecondary),
      ),
      onTap: () => context.push(
        '/o/rooms/house/$houseId/catalog/${item.id}/edit',
        extra: item,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Switch(
            value: item.available,
            onChanged: (v) => _toggleAvailable(ref, v),
          ),
          IconButton(
            icon: const Icon(Icons.archive_outlined),
            tooltip: 'Archive',
            onPressed: () => _archive(context, ref),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: Build the add/edit form**

Create `app/lib/features/ordering/presentation/catalog_item_form_screen.dart` — a `ConsumerStatefulWidget` with `TextEditingController`s for name, price, category. On save: validate name non-empty and price matches `^\d{1,8}(\.\d{1,2})?$` and `> 0`; call `createItem` (new) or `updateItem` (edit); on success `ref.invalidate(ownerCatalogProvider(houseId))` and `context.pop()`; on `DioException` show `apiErrorMessage`. Mirror the field/validation style of `features/rooms/.../room_form_screen.dart` (ground it for the exact `LabeledTextField` widget and button styles).

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../application/ordering_providers.dart';
import '../data/ordering_repository.dart';
import '../domain/models.dart';

class CatalogItemFormScreen extends ConsumerStatefulWidget {
  const CatalogItemFormScreen({
    required this.houseId,
    this.existing,
    super.key,
  });
  final String houseId;
  final CatalogItem? existing; // null = create

  @override
  ConsumerState<CatalogItemFormScreen> createState() =>
      _CatalogItemFormScreenState();
}

class _CatalogItemFormScreenState extends ConsumerState<CatalogItemFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name =
      TextEditingController(text: widget.existing?.name ?? '');
  late final TextEditingController _price = TextEditingController(
      text: widget.existing == null
          ? ''
          : widget.existing!.price.toStringAsFixed(2));
  late final TextEditingController _category =
      TextEditingController(text: widget.existing?.category ?? '');
  bool _busy = false;

  static final _priceRe = RegExp(r'^\d{1,8}(\.\d{1,2})?$');

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _category.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final repo = ref.read(orderingRepositoryProvider);
    final name = _name.text.trim();
    final price = _price.text.trim();
    final category = _category.text.trim();
    try {
      if (widget.existing == null) {
        await repo.createItem(widget.houseId,
            name: name, price: price, category: category);
      } else {
        await repo.updateItem(widget.existing!.id,
            name: name, price: price, category: category);
      }
      ref.invalidate(ownerCatalogProvider(widget.houseId));
      if (mounted) context.pop();
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit item' : 'Add item')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Name'),
              maxLength: 120,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            TextFormField(
              controller: _price,
              decoration: const InputDecoration(
                  labelText: 'Price', prefixText: '₱ '),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              validator: (v) {
                final s = (v ?? '').trim();
                if (!_priceRe.hasMatch(s)) return 'Enter a valid price';
                if (double.parse(s) <= 0) return 'Must be greater than zero';
                return null;
              },
            ),
            TextFormField(
              controller: _category,
              decoration: const InputDecoration(
                  labelText: 'Category (optional)'),
              maxLength: 60,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(editing ? 'Save' : 'Add item'),
            ),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 5: Register the routes** (do in Task 9 with the other routes, but verify the paths used above: `…/catalog`, `…/catalog/new`, `…/catalog/:itemId/edit`).

- [ ] **Step 6: Analyze + commit**

Run: `flutter analyze lib/features/ordering lib/features/rooms`
Expected: No issues (routes may show as unused until Task 9 — acceptable mid-task; if the analyzer flags missing routes it's a runtime concern, not analyze).

```bash
git add app/lib/features/ordering/presentation/owner_catalog_screen.dart \
        app/lib/features/ordering/presentation/catalog_item_form_screen.dart \
        app/lib/features/rooms/presentation/
git commit -m "feat(app): owner ordering toggle + catalog management screens"
```

---

### Task 6: Owner — Orders inbox + actions

**Files:**
- Create: `app/lib/features/ordering/presentation/owner_orders_screen.dart`

**Interfaces:**
- Consumes: `ownerOrdersProvider`, `orderingRepositoryProvider`, `orderStatusBadge`, `Order`, `OrderStatus`, `formatPeso`, `formatRelativeDate`, `apiErrorMessage`.
- Produces: route target `OwnerOrdersScreen(houseId)` at `/o/rooms/house/:houseId/orders`.

- [ ] **Step 1: Build the inbox**

Create `app/lib/features/ordering/presentation/owner_orders_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../application/ordering_providers.dart';
import '../data/ordering_repository.dart';
import '../domain/models.dart';
import 'widgets/order_badges.dart';

class OwnerOrdersScreen extends ConsumerWidget {
  const OwnerOrdersScreen({required this.houseId, super.key});
  final String houseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(ownerOrdersProvider(houseId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Orders'),
        bottom: orders.maybeWhen(
          data: (list) {
            final pending =
                list.where((o) => o.status == OrderStatus.pending).length;
            if (pending == 0) return null;
            return PreferredSize(
              preferredSize: const Size.fromHeight(28),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 0, 8),
                  child: Text('$pending awaiting confirmation',
                      style: TextStyle(color: context.colors.warning)),
                ),
              ),
            );
          },
          orElse: () => null,
        ),
      ),
      body: orders.when(
        loading: () => const SkeletonList(rows: 4),
        error: (e, _) => ErrorRetryView(
          error: e,
          onRetry: () => ref.invalidate(ownerOrdersProvider(houseId)),
        ),
        data: (list) => list.isEmpty
            ? const EmptyStateView(
                icon: Icons.receipt_long_outlined,
                title: 'No orders yet',
                message: 'Orders from your tenants will appear here.')
            : RefreshIndicator(
                onRefresh: () =>
                    ref.refresh(ownerOrdersProvider(houseId).future),
                child: ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) =>
                      _OwnerOrderCard(houseId: houseId, order: list[i]),
                ),
              ),
      ),
    );
  }
}

class _OwnerOrderCard extends ConsumerStatefulWidget {
  const _OwnerOrderCard({required this.houseId, required this.order});
  final String houseId;
  final Order order;

  @override
  ConsumerState<_OwnerOrderCard> createState() => _OwnerOrderCardState();
}

class _OwnerOrderCardState extends ConsumerState<_OwnerOrderCard> {
  bool _busy = false;

  Future<void> _run(Future<Order> Function(OrderingRepository) action) async {
    setState(() => _busy = true);
    try {
      await action(ref.read(orderingRepositoryProvider));
      ref.invalidate(ownerOrdersProvider(widget.houseId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmDialog(String title, String body, String action,
      {bool danger = false}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: danger
                ? TextButton.styleFrom(foregroundColor: ctx.colors.danger)
                : null,
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _decline() async {
    final controller = TextEditingController();
    final reason = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Decline order?'),
        content: TextField(
          controller: controller,
          maxLength: 280,
          decoration:
              const InputDecoration(labelText: 'Reason (optional)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            style: TextButton.styleFrom(foregroundColor: ctx.colors.danger),
            child: const Text('Decline'),
          ),
        ],
      ),
    );
    if (reason == null) return; // dismissed
    await _run((r) => r.decline(widget.order.id,
        reason: reason.isEmpty ? null : reason));
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              orderStatusBadge(context, o.status),
              Text(formatRelativeDate(o.createdAt),
                  style: TextStyle(color: colors.textSecondary, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 8),
          for (final l in o.lines)
            Text('${l.quantity}× ${l.nameSnapshot}'
                '  ·  ${formatPeso(l.lineTotal)}'),
          if (o.note != null && o.note!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('Note: ${o.note}',
                style: TextStyle(
                    color: colors.textSecondary,
                    fontStyle: FontStyle.italic)),
          ],
          const SizedBox(height: 8),
          Text('Total ${formatPeso(o.total)}',
              style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          _actions(o),
        ],
      ),
    );
  }

  Widget _actions(Order o) {
    if (_busy) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: SizedBox(
            height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    return Wrap(
      spacing: 8,
      children: switch (o.status) {
        OrderStatus.pending => [
            FilledButton(
              onPressed: () async {
                if (await _confirmDialog(
                    'Confirm order?',
                    'A bill for ${formatPeso(o.total)} will be created for the tenant.',
                    'Confirm')) {
                  await _run((r) => r.confirm(o.id));
                }
              },
              child: const Text('Confirm'),
            ),
            OutlinedButton(onPressed: _decline, child: const Text('Decline')),
          ],
        OrderStatus.confirmed => [
            FilledButton(
                onPressed: () => _run((r) => r.fulfill(o.id)),
                child: const Text('Mark delivered')),
            OutlinedButton(
              onPressed: () async {
                if (await _confirmDialog(
                    'Cancel order?',
                    'This voids the linked bill (${formatPeso(o.total)}). This cannot be undone.',
                    'Cancel order',
                    danger: true)) {
                  await _run((r) => r.cancel(o.id));
                }
              },
              child: const Text('Cancel order'),
            ),
          ],
        _ => [
            if (o.declineReason != null)
              Text('Reason: ${o.declineReason}',
                  style: TextStyle(color: context.colors.textSecondary)),
          ],
      },
    );
  }
}
```

- [ ] **Step 2: Analyze + commit**

Run: `flutter analyze lib/features/ordering/presentation/owner_orders_screen.dart`
Expected: No issues.

```bash
git add app/lib/features/ordering/presentation/owner_orders_screen.dart
git commit -m "feat(app): owner order inbox — confirm/decline/fulfill/cancel"
```

---

### Task 7: Tenant — Catalog browse + cart + place order

**Files:**
- Create: `app/lib/features/ordering/presentation/tenant_catalog_screen.dart`

**Interfaces:**
- Consumes: `tenantCatalogProvider`, `orderCartProvider(tenancyId)` (the `OrderCart` notifier), `orderingRepositoryProvider`, `tenantOrdersProvider` (to invalidate after placing), `formatPeso`, `apiErrorMessage`.
- Produces: route target `TenantCatalogScreen(tenancyId)` at `/t/home/order`.

- [ ] **Step 1: Build the catalog + cart screen**

Create `app/lib/features/ordering/presentation/tenant_catalog_screen.dart`. Browse list with a stepper per item (add/decrement via the cart notifier), a bottom "cart" bar showing item count + total and a "Review & place" action that opens a bottom sheet (line review + optional note + Place button). On place: call `placeOrder(tenancyId, lines: cart.lines, note: cart.note)`, then `cart.clear()`, invalidate `tenantOrdersProvider(tenancyId)`, pop the sheet, and navigate to the tracker (`/t/home/orders`).

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../application/ordering_providers.dart';
import '../data/ordering_repository.dart';
import '../domain/models.dart';

class TenantCatalogScreen extends ConsumerWidget {
  const TenantCatalogScreen({required this.tenancyId, super.key});
  final String tenancyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(tenantCatalogProvider(tenancyId));
    final cart = ref.watch(orderCartProvider(tenancyId));
    return Scaffold(
      appBar: AppBar(title: const Text('Order')),
      bottomNavigationBar: cart.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(
                  onPressed: () => _openCart(context, ref),
                  child: Text(
                      'Review · ${cart.count} item(s) · ${formatPeso(cart.total)}'),
                ),
              ),
            ),
      body: catalog.when(
        loading: () => const SkeletonList(rows: 5),
        error: (e, _) => ErrorRetryView(
          error: e,
          onRetry: () => ref.invalidate(tenantCatalogProvider(tenancyId)),
        ),
        data: (items) => items.isEmpty
            ? const EmptyStateView(
                icon: Icons.shopping_bag_outlined,
                title: 'Nothing available',
                message: 'Your landlord hasn’t listed any items yet.')
            : RefreshIndicator(
                onRefresh: () =>
                    ref.refresh(tenantCatalogProvider(tenancyId).future),
                child: ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) =>
                      _CatalogRow(tenancyId: tenancyId, item: items[i]),
                ),
              ),
      ),
    );
  }

  void _openCart(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CartSheet(tenancyId: tenancyId),
    );
  }
}

class _CatalogRow extends ConsumerWidget {
  const _CatalogRow({required this.tenancyId, required this.item});
  final String tenancyId;
  final CatalogItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(orderCartProvider(tenancyId));
    final qty = cart.items[item] ?? 0;
    final notifier = ref.read(orderCartProvider(tenancyId).notifier);
    return ListTile(
      title: Text(item.name),
      subtitle: Text(formatPeso(item.price),
          style: TextStyle(color: context.colors.textSecondary)),
      trailing: qty == 0
          ? OutlinedButton(
              onPressed: () => notifier.add(item), child: const Text('Add'))
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                    onPressed: () => notifier.decrement(item),
                    icon: const Icon(Icons.remove)),
                Text('$qty'),
                IconButton(
                    onPressed: () => notifier.add(item),
                    icon: const Icon(Icons.add)),
              ],
            ),
    );
  }
}

class _CartSheet extends ConsumerStatefulWidget {
  const _CartSheet({required this.tenancyId});
  final String tenancyId;

  @override
  ConsumerState<_CartSheet> createState() => _CartSheetState();
}

class _CartSheetState extends ConsumerState<_CartSheet> {
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _place() async {
    final notifier = ref.read(orderCartProvider(widget.tenancyId).notifier);
    final cart = ref.read(orderCartProvider(widget.tenancyId));
    setState(() => _busy = true);
    try {
      await ref.read(orderingRepositoryProvider).placeOrder(
            widget.tenancyId,
            lines: cart.lines,
            note: _note.text.trim().isEmpty ? null : _note.text.trim(),
          );
      notifier.clear();
      ref.invalidate(tenantOrdersProvider(widget.tenancyId));
      if (mounted) {
        Navigator.pop(context);
        context.push('/t/home/orders');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(orderCartProvider(widget.tenancyId));
    final notifier = ref.read(orderCartProvider(widget.tenancyId).notifier);
    return Padding(
      padding: EdgeInsets.only(
        left: 16, right: 16, top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Your order',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          for (final e in cart.items.entries)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text('${e.value}× ${e.key.name}')),
                Text(formatPeso(e.key.price * e.value)),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => notifier.decrement(e.key),
                ),
              ],
            ),
          const Divider(),
          Align(
            alignment: Alignment.centerRight,
            child: Text('Total ${formatPeso(cart.total)}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          TextField(
            controller: _note,
            maxLength: 280,
            decoration:
                const InputDecoration(labelText: 'Note (optional)'),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: (_busy || cart.isEmpty) ? null : _place,
            child: _busy
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Place order'),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 2: Analyze + commit**

Run: `flutter analyze lib/features/ordering/presentation/tenant_catalog_screen.dart`
Expected: No issues. (Note: the generated cart provider name is `orderCartProvider` — confirm the codegen name matches the `OrderCart` class.)

```bash
git add app/lib/features/ordering/presentation/tenant_catalog_screen.dart
git commit -m "feat(app): tenant catalog browse + cart + place order"
```

---

### Task 8: Tenant — My Orders tracker + Pay deep-link + cancel

**Files:**
- Create: `app/lib/features/ordering/presentation/tenant_orders_screen.dart`

**Interfaces:**
- Consumes: `tenantOrdersProvider`, `orderingRepositoryProvider`, `orderStatusBadge`, `formatPeso`, `formatRelativeDate`, `apiErrorMessage`, go_router for the `/t/bills/bill/:billId` deep-link.
- Produces: route target `TenantOrdersScreen(tenancyId)` at `/t/home/orders`.

- [ ] **Step 1: Build the tracker**

Create `app/lib/features/ordering/presentation/tenant_orders_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../application/ordering_providers.dart';
import '../data/ordering_repository.dart';
import '../domain/models.dart';
import 'widgets/order_badges.dart';

class TenantOrdersScreen extends ConsumerWidget {
  const TenantOrdersScreen({required this.tenancyId, super.key});
  final String tenancyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(tenantOrdersProvider(tenancyId));
    return Scaffold(
      appBar: AppBar(title: const Text('My orders')),
      body: orders.when(
        loading: () => const SkeletonList(rows: 4),
        error: (e, _) => ErrorRetryView(
          error: e,
          onRetry: () => ref.invalidate(tenantOrdersProvider(tenancyId)),
        ),
        data: (list) => list.isEmpty
            ? const EmptyStateView(
                icon: Icons.shopping_bag_outlined,
                title: 'No orders yet',
                message: 'Place an order from the catalog and track it here.')
            : RefreshIndicator(
                onRefresh: () =>
                    ref.refresh(tenantOrdersProvider(tenancyId).future),
                child: ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) =>
                      _TenantOrderCard(tenancyId: tenancyId, order: list[i]),
                ),
              ),
      ),
    );
  }
}

class _TenantOrderCard extends ConsumerStatefulWidget {
  const _TenantOrderCard({required this.tenancyId, required this.order});
  final String tenancyId;
  final Order order;

  @override
  ConsumerState<_TenantOrderCard> createState() => _TenantOrderCardState();
}

class _TenantOrderCardState extends ConsumerState<_TenantOrderCard> {
  bool _busy = false;

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel order?'),
        content: const Text('This request will be withdrawn.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: ctx.colors.danger),
            child: const Text('Cancel order'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(orderingRepositoryProvider).cancel(widget.order.id);
      ref.invalidate(tenantOrdersProvider(widget.tenancyId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              orderStatusBadge(context, o.status),
              Text(formatRelativeDate(o.createdAt),
                  style: TextStyle(color: colors.textSecondary, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 8),
          for (final l in o.lines)
            Text('${l.quantity}× ${l.nameSnapshot}'),
          const SizedBox(height: 4),
          Text('Total ${formatPeso(o.total)}',
              style: const TextStyle(fontWeight: FontWeight.w600)),
          if (o.status == OrderStatus.declined && o.declineReason != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Declined: ${o.declineReason}',
                  style: TextStyle(color: colors.danger)),
            ),
          const SizedBox(height: 8),
          if (_busy)
            const SizedBox(
                height: 18, width: 18,
                child: CircularProgressIndicator(strokeWidth: 2))
          else
            Wrap(
              spacing: 8,
              children: [
                if (o.status == OrderStatus.confirmed && o.linkedBillId != null)
                  FilledButton(
                    onPressed: () =>
                        context.push('/t/bills/bill/${o.linkedBillId}'),
                    child: const Text('Pay'),
                  ),
                if (o.status == OrderStatus.pending)
                  OutlinedButton(
                      onPressed: _cancel, child: const Text('Cancel')),
              ],
            ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 2: Analyze + commit**

Run: `flutter analyze lib/features/ordering/presentation/tenant_orders_screen.dart`
Expected: No issues.

```bash
git add app/lib/features/ordering/presentation/tenant_orders_screen.dart
git commit -m "feat(app): tenant order tracker — Pay deep-link + cancel"
```

---

### Task 9: Routing wiring + entry points + full verification

**Files:**
- Modify: `app/lib/core/router/app_router.dart`
- Modify: the tenant home host screen under `app/lib/features/my_room/presentation/` (add the conditional Order entry).

**Interfaces:**
- Consumes: all screens from Tasks 5–8.
- Produces: navigable routes; entry points wired.

- [ ] **Step 1: Register owner routes under the Rooms branch**

In `app_router.dart`, locate the owner Rooms `StatefulShellBranch` (the branch serving `/o/rooms`). Add nested routes to the house-detail route (ground the exact existing `/o/rooms/...` house path; the catalog/orders routes hang off the house id):

```dart
// within the owner rooms branch, on/under the house detail GoRoute:
GoRoute(
  path: 'house/:houseId/catalog',
  pageBuilder: (context, state) => bubbleRevealPage(
    state: state,
    child: OwnerCatalogScreen(houseId: state.pathParameters['houseId']!),
  ),
  routes: [
    GoRoute(
      path: 'new',
      pageBuilder: (context, state) => MaterialPage(
        fullscreenDialog: true,
        child: CatalogItemFormScreen(
            houseId: state.pathParameters['houseId']!),
      ),
    ),
    GoRoute(
      path: ':itemId/edit',
      pageBuilder: (context, state) => MaterialPage(
        fullscreenDialog: true,
        child: CatalogItemFormScreen(
          houseId: state.pathParameters['houseId']!,
          existing: state.extra as CatalogItem?,
        ),
      ),
    ),
  ],
),
GoRoute(
  path: 'house/:houseId/orders',
  pageBuilder: (context, state) => bubbleRevealPage(
    state: state,
    child: OwnerOrdersScreen(houseId: state.pathParameters['houseId']!),
  ),
),
```

> If the existing house path is e.g. `/o/rooms` → `house/:houseId` already, nest these **under** that `house/:houseId` route as relative children (`path: 'catalog'`, `path: 'orders'`) and update the `context.push` URLs in Task 5 to match. Ground the exact existing nesting before writing — the push URLs and the route paths must agree.

- [ ] **Step 2: Register tenant routes under the Home branch**

Add to the tenant Home `StatefulShellBranch` (serving `/t/home`):

```dart
GoRoute(
  path: 'order',
  pageBuilder: (context, state) => bubbleRevealPage(
    state: state,
    child: TenantCatalogScreen(tenancyId: state.extra as String? ?? ''),
  ),
),
GoRoute(
  path: 'orders',
  pageBuilder: (context, state) => bubbleRevealPage(
    state: state,
    child: TenantOrdersScreen(tenancyId: state.extra as String? ?? ''),
  ),
),
```

> The tenant routes need the **tenancyId**. Prefer passing it via `extra` from the home screen (Step 4), where the tenancy is already loaded. If the home screen already knows the tenancyId, pass it; if routes can be reached without it, read it from the tenant's room/tenancy provider inside the screen instead of `state.extra`. Ground the my_room provider that exposes the active tenancy id and wire whichever is cleaner — do not leave an empty-string fallback in the shipped code.

- [ ] **Step 3: Add imports** for the four screens + `CatalogItem` to `app_router.dart`.

- [ ] **Step 4: Add the tenant Home entry point**

On the tenant home / my-room screen, when the tenancy's house has ordering enabled, add an entry that navigates to the catalog (passing the tenancyId):

```dart
if (tenancy.house.orderingEnabled) // ground the exact field on the my_room model
  ListTile(
    leading: const Icon(Icons.shopping_bag_outlined),
    title: const Text('Order food & supplies'),
    subtitle: const Text('Browse the catalog and track your orders'),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => context.push('/t/home/order', extra: tenancy.id),
  ),
```

Confirm the my_room model exposes the house `orderingEnabled` flag and the tenancy id; if `orderingEnabled` is not parsed in the my_room model, add it (additive `fromJson`, default `false`). Also add a smaller "My orders" affordance (e.g. an app-bar action or a second ListTile → `context.push('/t/home/orders', extra: tenancy.id)`).

- [ ] **Step 5: Full analyze**

Run: `flutter analyze`
Expected: "No issues found!" across the whole app. Fix any unused-import / missing-case / nullable warnings the new code introduced.

- [ ] **Step 6: Full test suite**

Run: `flutter test`
Expected: all tests pass (existing + the two new ordering test files). Backend untouched.

- [ ] **Step 7: Manual smoke on the physical device** (per `CLAUDE.md` — never launch an emulator on this machine)

```bash
adb devices                       # confirm the USB device is attached
adb reverse tcp:3001 tcp:3001
cd app && flutter run \
  --dart-define=API_BASE_URL=http://127.0.0.1:3001
```

Verify, with a PRO owner + a tenant in the same house:
- Owner: house detail → enable ordering → Catalog → add an item (₱) → it appears; toggle availability; archive it (confirm dialog).
- Tenant: home shows "Order food & supplies" → catalog → add to cart → place order (with a note).
- Owner: Orders inbox shows the PENDING order + count → Confirm (dialog warns a bill is created) → status CONFIRMED.
- Tenant: My orders shows CONFIRMED → Pay → lands on the linked bill detail (type "Order") → submit payment works.
- Owner: Mark delivered → FULFILLED. Cancel a CONFIRMED order → linked bill voided.
- Non-PRO owner: enabling ordering shows the Pro message (403 handled), not a crash.

- [ ] **Step 8: Commit**

```bash
git add app/lib/core/router/app_router.dart app/lib/features/my_room/presentation/
git commit -m "feat(app): wire ordering routes + owner/tenant entry points"
```

---

## Self-Review (against PHASE3.md §Surfaces)

- **Owner: house detail Ordering toggle, non-PRO upsell** → Task 5 (toggle + 403 handling). ✓
- **Owner: Catalog list/add/edit/archive (name, ₱, category, available switch)** → Task 5. ✓
- **Owner: Orders inbox, status badge + PENDING count, confirm/decline/fulfill, confirm dialogs on money/destructive** → Task 6. ✓
- **Tenant: Order entry when enabled → catalog → cart (item×qty + note) → place** → Tasks 7, 9. ✓
- **Tenant: My Orders tracker, status badge, Pay on CONFIRMED → linked bill (existing submit-payment flow)** → Task 8 (deep-link to `/t/bills/bill/:billId`). ✓
- **Tenant cancel while PENDING; owner cancel CONFIRMED (voids bill)** → Tasks 6 & 8 (shared cancel endpoint). ✓
- **Money ₱ + tabular figures; badges color+icon+label** → `formatPeso` + `orderStatusBadge` everywhere. ✓ (If a tabular-figures `fontFeatures` style is used elsewhere for amounts, apply it to the Total lines — ground `bill_detail_screen.dart`.)
- **Admin web out of scope** → not touched. ✓

**Type consistency check:** `Order.linkedBillId` (Task 1) is the field read in Tasks 6/8 (not `billId`/`bill`). Repository method names (Task 2) match provider calls (Task 3) and screen calls (Tasks 5–8): `confirm/decline/fulfill/cancel/placeOrder/ownerOrders/tenantOrders/ownerCatalog/tenantCatalog/createItem/updateItem/archiveItem`. Cart provider generated name `orderCartProvider(tenancyId)` with notifier methods `add/decrement/setNote/clear` + `CartState.{items,note,total,count,isEmpty,lines}`. `OrderStatus` arms are exhaustive in every `switch`.

**Open grounding items the implementer must resolve (flagged inline, not placeholders):**
1. Exact owner house-detail host file + its house provider name (Task 5 Step 1).
2. Whether the rooms `House` / my_room tenancy models already parse `orderingEnabled` (add if missing — additive).
3. Exact existing `/o/rooms` house route nesting, so catalog/orders push URLs and route paths agree (Task 9 Step 1).
4. The my_room provider exposing the active tenancy id for the tenant entry point (Task 9 Steps 2/4).
5. `FakeAdapter` helper property names (Task 2 Step 1).
