# Owner Billing Management Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let owners add one-off charges, view per-tenancy bill history, and void bills from the Flutter app, using three existing backend endpoints that currently have no callers.

**Architecture:** Extend the `bills` feature as the single billing data source (spec Approach A): three new `BillsRepository` methods + one new provider, a reusable `TenancyBillsSection` widget embedded in `TenantDetailScreen`, a new `AddChargeScreen` fullscreen-dialog route, and a `canVoid` flag on the existing shared `BillDetailScreen`. Zero backend changes.

**Tech Stack:** Flutter 3 (Dart SDK ^3.8.1), flutter_riverpod 2.6.1 + riverpod_annotation codegen (build_runner), go_router 17, dio 5. Tests: flutter_test; repository tests use the existing `FakeAdapter` harness (`app/test/helpers/fake_adapter.dart` — real `Dio` via `dioWithAdapter`, canned JSON, no network); widget tests use a hand-written `FakeBillsRepository` with `ProviderScope` overrides. Feature test files live under `app/test/features/bills/`.

**Spec:** `docs/superpowers/specs/2026-07-03-owner-billing-management-design.md`

## Global Constraints

- **Zero backend changes.** Only files under `app/` (and this plan's doc) may change.
- All `flutter` / `dart` commands run from the `app/` directory.
- **Never launch Android emulators** (project CLAUDE.md). Manual verification uses the USB device: `adb reverse tcp:3001 tcp:3001` and `--dart-define=API_BASE_URL=http://127.0.0.1:3001`.
- After editing any `@riverpod`-annotated file, run `dart run build_runner build --delete-conflicting-outputs` before analyze/test.
- Error copy convention: surface server messages via `apiErrorMessage(e)` from `core/api/api_client.dart`.
- Currency/date display: `formatPeso` / `formatDate` from `core/utils/formats.dart`.
- Backend contract (existing): `POST /tenancies/:id/bills` body `{description, amount, dueDate}` (dueDate ISO `YYYY-MM-DD`; amount positive, ≤2 decimals); `GET /tenancies/:id/bills` returns the same JSON shape as `/bills/me`; `POST /bills/:id/void` body `{reason}` (non-empty; shown to the tenant).

---

### Task 1: Bills data layer — repository methods + tenancyBills provider

**Files:**

- Modify: `app/lib/features/bills/data/bills_repository.dart`
- Modify: `app/lib/features/bills/application/bills_providers.dart`
- Test: `app/test/features/bills/bills_repository_test.dart` (extend existing)

**Interfaces:**

- Consumes: existing `Bill.fromJson` (`features/bills/domain/models.dart`), `dioProvider`.
- Produces (later tasks rely on these exact signatures):
  - `Future<List<Bill>> BillsRepository.tenancyBills(String tenancyId)`
  - `Future<Bill> BillsRepository.createCharge(String tenancyId, {required String description, required double amount, required DateTime dueDate})`
  - `Future<void> BillsRepository.voidBill(String billId, {required String reason})`
  - `tenancyBillsProvider(String tenancyId)` → `AsyncValue<List<Bill>>`

Repository behavior follows the existing convention: extend
`app/test/features/bills/bills_repository_test.dart` using the `FakeAdapter`
helper already in that file's imports.

- [ ] **Step 1: Write the failing repository tests**

In `app/test/features/bills/bills_repository_test.dart`, add three groups at the end of `main()` (the file's `_billJson` helper, `adapter`, and `repo` from `setUp` already exist):

```dart
  group('tenancyBills', () {
    test('hits /tenancies/<id>/bills and maps the list', () async {
      adapter.on('GET', '/tenancies/t1/bills', json: [
        _billJson(id: 'b1', type: 'EXTRA', status: 'UNPAID'),
      ]);

      final bills = await repo.tenancyBills('t1');

      expect(adapter.lastRequest.path, '/tenancies/t1/bills');
      expect(bills.single.id, 'b1');
      expect(bills.single.type, BillType.extra);
    });
  });

  group('createCharge', () {
    test('POSTs description, amount, and date-only dueDate', () async {
      adapter.on('POST', '/tenancies/t1/bills',
          json: _billJson(id: 'new1', type: 'EXTRA'));

      final bill = await repo.createCharge(
        't1',
        description: 'Electricity — May 2026',
        amount: 450.5,
        dueDate: DateTime(2026, 7, 5, 14, 30),
      );

      expect(adapter.lastRequest.method, 'POST');
      expect(adapter.lastRequest.body, {
        'description': 'Electricity — May 2026',
        'amount': 450.5,
        'dueDate': '2026-07-05',
      });
      expect(bill.id, 'new1');
    });
  });

  group('voidBill', () {
    test('POSTs the reason to /bills/<id>/void', () async {
      adapter.on('POST', '/bills/b9/void', json: _billJson(id: 'b9'));

      await repo.voidBill('b9', reason: 'Wrong amount');

      expect(adapter.lastRequest.path, '/bills/b9/void');
      expect(adapter.lastRequest.body, {'reason': 'Wrong amount'});
    });
  });
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `flutter test test/features/bills/bills_repository_test.dart`
Expected: FAIL — compile error: `tenancyBills`, `createCharge`, `voidBill` are not defined on `BillsRepository`.

- [ ] **Step 3: Add the three repository methods**

In `app/lib/features/bills/data/bills_repository.dart`, add inside `class BillsRepository` (after `ownerBills`, before `submitPayment`):

```dart
  /// Owner: a tenancy's bill history (excludes voided), newest due date first.
  /// Same JSON shape as /bills/me, so [Bill.fromJson] parses it unchanged.
  Future<List<Bill>> tenancyBills(String tenancyId) async {
    final response = await _dio.get('/tenancies/$tenancyId/bills');
    return [
      for (final bill in response.data as List)
        Bill.fromJson(bill as Map<String, dynamic>),
    ];
  }

  /// Owner: add a one-off EXTRA charge (electricity, penalty, ...) to a
  /// tenancy. The server rejects archived tenancies and locked rooms.
  Future<Bill> createCharge(
    String tenancyId, {
    required String description,
    required double amount,
    required DateTime dueDate,
  }) async {
    final response = await _dio.post(
      '/tenancies/$tenancyId/bills',
      data: {
        'description': description,
        'amount': amount,
        'dueDate': dueDate.toIso8601String().split('T').first,
      },
    );
    return Bill.fromJson(response.data as Map<String, dynamic>);
  }

  /// Owner: void (cancel) a bill. The reason is shown to the tenant; the
  /// server auto-rejects pending submissions and 409s on re-void.
  Future<void> voidBill(String billId, {required String reason}) async {
    await _dio.post('/bills/$billId/void', data: {'reason': reason});
  }
```

- [ ] **Step 4: Add the tenancyBills provider**

In `app/lib/features/bills/application/bills_providers.dart`, add after `billDetail`:

```dart
/// Owner: one tenancy's bill history, newest due date first. Feeds the
/// Bills section on the tenant detail screen.
@riverpod
Future<List<Bill>> tenancyBills(Ref ref, String tenancyId) {
  return ref.watch(billsRepositoryProvider).tenancyBills(tenancyId);
}
```

- [ ] **Step 5: Regenerate codegen, run the tests, analyze**

Run (from `app/`):

```bash
dart run build_runner build --delete-conflicting-outputs
flutter test test/features/bills/bills_repository_test.dart
flutter analyze
```

Expected: build_runner writes `bills_providers.g.dart` with `tenancyBillsProvider`; all tests pass; analyze reports **No issues found**.

- [ ] **Step 6: Commit**

```bash
git add lib/features/bills/data/bills_repository.dart lib/features/bills/application/bills_providers.dart lib/features/bills/application/bills_providers.g.dart test/features/bills/bills_repository_test.dart
git commit -m "feat(app): bills data layer for owner charge, void, tenancy history"
```

---

### Task 2: TenancyBillsSection widget + embed in TenantDetailScreen

**Files:**

- Create: `app/test/helpers/fake_bills_repository.dart`
- Create: `app/test/features/bills/tenancy_bills_section_test.dart`
- Create: `app/lib/features/bills/presentation/widgets/tenancy_bills_section.dart`
- Modify: `app/lib/features/rooms/presentation/tenant_detail_screen.dart`

**Interfaces:**

- Consumes: `tenancyBillsProvider` + repository methods from Task 1; `SectionHeader` (`core/widgets/async_states.dart`); `billStatusBadge` + `BillTypeIcon` extension (`features/bills/presentation/widgets/badges.dart`); `apiErrorMessage`; `formatPeso`/`formatDate`.
- Produces: `TenancyBillsSection({required String tenancyId, required String roomId, required bool canAdd})` — public widget; Task 3's route path `/o/rooms/room/:roomId/tenancy/:tenancyId/add-charge` (button target); `FakeBillsRepository` + `makeBill` test helpers reused by Tasks 3–4.

- [ ] **Step 1: Write the shared test fakes**

Create `app/test/helpers/fake_bills_repository.dart`:

```dart
import 'package:boarding_house/features/bills/data/bills_repository.dart';
import 'package:boarding_house/features/bills/domain/models.dart';
import 'package:boarding_house/features/bills/domain/owner_bill.dart';
import 'package:image_picker/image_picker.dart';

Bill makeBill({
  String id = 'b1',
  BillType type = BillType.extra,
  String description = 'Electricity',
  double amount = 500,
  DateTime? dueDate,
  BillStatus status = BillStatus.unpaid,
  double approvedTotal = 0,
  double pendingTotal = 0,
}) =>
    Bill(
      id: id,
      type: type,
      description: description,
      amount: amount,
      dueDate: dueDate ?? DateTime(2026, 7, 10),
      status: status,
      approvedTotal: approvedTotal,
      pendingTotal: pendingTotal,
      payments: const [],
    );

/// Hand-written fake (no mocking lib in this repo). Configure the *Result
/// fields, then assert on the recorded *Call records.
class FakeBillsRepository implements BillsRepository {
  List<Bill> tenancyBillsResult = [];
  Bill? billDetailResult;
  Object? error;

  ({String tenancyId, String description, double amount, DateTime dueDate})?
      createChargeCall;
  ({String billId, String reason})? voidBillCall;

  @override
  Future<List<Bill>> tenancyBills(String tenancyId) async {
    if (error != null) throw error!;
    return tenancyBillsResult;
  }

  @override
  Future<Bill> createCharge(
    String tenancyId, {
    required String description,
    required double amount,
    required DateTime dueDate,
  }) async {
    if (error != null) throw error!;
    createChargeCall = (
      tenancyId: tenancyId,
      description: description,
      amount: amount,
      dueDate: dueDate,
    );
    return makeBill(description: description, amount: amount, dueDate: dueDate);
  }

  @override
  Future<void> voidBill(String billId, {required String reason}) async {
    if (error != null) throw error!;
    voidBillCall = (billId: billId, reason: reason);
  }

  @override
  Future<Bill> billDetail(String billId) async =>
      billDetailResult ?? makeBill(id: billId);

  @override
  Future<List<Bill>> myBills() async => [];

  @override
  Future<List<OwnerBill>> ownerBills({BillStatus? status}) async => [];

  @override
  Future<void> submitPayment(
    String billId, {
    required double amount,
    required XFile proof,
  }) async {}
}
```

- [ ] **Step 2: Write the failing widget test**

Create `app/test/features/bills/tenancy_bills_section_test.dart`:

```dart
import 'package:boarding_house/features/bills/data/bills_repository.dart';
import 'package:boarding_house/features/bills/presentation/widgets/tenancy_bills_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_bills_repository.dart';

Widget _wrap(FakeBillsRepository fake, {bool canAdd = true}) {
  return ProviderScope(
    overrides: [billsRepositoryProvider.overrideWithValue(fake)],
    child: MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: TenancyBillsSection(
            tenancyId: 't1',
            roomId: 'r1',
            canAdd: canAdd,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('shows empty hint when the tenancy has no bills', (tester) async {
    await tester.pumpWidget(_wrap(FakeBillsRepository()));
    await tester.pumpAndSettle();
    expect(find.text('No bills for this tenancy yet.'), findsOneWidget);
  });

  testWidgets('collapses to 5 rows and expands in place', (tester) async {
    final fake = FakeBillsRepository()
      ..tenancyBillsResult = [
        for (var i = 0; i < 7; i++)
          makeBill(id: 'b$i', description: 'Charge $i'),
      ];
    await tester.pumpWidget(_wrap(fake));
    await tester.pumpAndSettle();

    expect(find.textContaining('Charge '), findsNWidgets(5));
    expect(find.text('Show all (7)'), findsOneWidget);

    await tester.tap(find.text('Show all (7)'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Charge '), findsNWidgets(7));
    expect(find.text('Show less'), findsOneWidget);
  });

  testWidgets('hides Add charge when canAdd is false', (tester) async {
    await tester.pumpWidget(_wrap(FakeBillsRepository(), canAdd: false));
    await tester.pumpAndSettle();
    expect(find.text('Add charge'), findsNothing);
  });

  testWidgets('shows Add charge when canAdd is true', (tester) async {
    await tester.pumpWidget(_wrap(FakeBillsRepository()));
    await tester.pumpAndSettle();
    expect(find.text('Add charge'), findsOneWidget);
  });
}
```

- [ ] **Step 3: Run the test to verify it fails**

Run: `flutter test test/features/bills/tenancy_bills_section_test.dart`
Expected: FAIL — compile error, `tenancy_bills_section.dart` does not exist.

- [ ] **Step 4: Implement TenancyBillsSection**

Create `app/lib/features/bills/presentation/widgets/tenancy_bills_section.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formats.dart';
import '../../../../core/widgets/async_states.dart';
import '../../application/bills_providers.dart';
import '../../domain/models.dart';
import 'badges.dart';

/// Owner-facing bill history for one tenancy: the 5 most recent bills with an
/// in-place "Show all" expander and an Add-charge entry point. Embedded in
/// TenantDetailScreen between the Guests and Statement sections.
class TenancyBillsSection extends ConsumerStatefulWidget {
  const TenancyBillsSection({
    super.key,
    required this.tenancyId,
    required this.roomId,
    required this.canAdd,
  });

  final String tenancyId;
  final String roomId;

  /// Archived tenancies cannot receive new charges (server-enforced too).
  final bool canAdd;

  @override
  ConsumerState<TenancyBillsSection> createState() =>
      _TenancyBillsSectionState();
}

class _TenancyBillsSectionState extends ConsumerState<TenancyBillsSection> {
  static const _collapsedCount = 5;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final bills = ref.watch(tenancyBillsProvider(widget.tenancyId));
    return Column(
      children: [
        SectionHeader(
          title: 'Bills',
          trailing: widget.canAdd
              ? TextButton(
                  onPressed: () => context.push(
                    '/o/rooms/room/${widget.roomId}'
                    '/tenancy/${widget.tenancyId}/add-charge',
                  ),
                  child: const Text('Add charge'),
                )
              : null,
        ),
        bills.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => _SectionError(
            error: error,
            onRetry: () =>
                ref.invalidate(tenancyBillsProvider(widget.tenancyId)),
          ),
          data: (list) {
            if (list.isEmpty) {
              return const _Hint('No bills for this tenancy yet.');
            }
            final visible =
                _expanded ? list : list.take(_collapsedCount).toList();
            return Column(
              children: [
                for (final bill in visible) _BillRow(bill: bill),
                if (list.length > _collapsedCount)
                  TextButton(
                    onPressed: () => setState(() => _expanded = !_expanded),
                    child: Text(
                      _expanded ? 'Show less' : 'Show all (${list.length})',
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow({required this.bill});

  final Bill bill;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    return Column(
      children: [
        ListTile(
          onTap: () => context.push('/o/bills/bill/${bill.id}'),
          leading: Icon(bill.type.icon, color: colors.textSecondary),
          title: Text(bill.description),
          subtitle: Text(
            '${bill.type.label} · due ${formatDate(bill.dueDate)}',
            style: theme.textTheme.bodySmall!
                .copyWith(color: colors.textSecondary),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatPeso(bill.amount),
                style: theme.textTheme.labelMedium!.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 4),
              billStatusBadge(context, bill.status),
            ],
          ),
        ),
        Divider(height: 0.5, indent: 56, color: colors.divider),
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        text,
        style: Theme.of(context)
            .textTheme
            .bodyMedium!
            .copyWith(color: context.colors.textSecondary),
      ),
    );
  }
}

class _SectionError extends StatelessWidget {
  const _SectionError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              apiErrorMessage(error),
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium!
                  .copyWith(color: colors.textSecondary),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
```

Note: `FontFeature` comes from `dart:ui` but is re-exported by `package:flutter/material.dart` — no extra import needed (same usage as `bill_detail_screen.dart`).

- [ ] **Step 5: Run the test to verify it passes**

Run: `flutter test test/features/bills/tenancy_bills_section_test.dart`
Expected: PASS (4 tests).

- [ ] **Step 6: Embed the section in TenantDetailScreen**

In `app/lib/features/rooms/presentation/tenant_detail_screen.dart`:

Add import (with the other feature imports, after the subscription imports):

```dart
import '../../bills/presentation/widgets/tenancy_bills_section.dart';
```

In the `ListView` children, between `_GuestsSection(...)` and `_StatementSection(...)`, insert:

```dart
              TenancyBillsSection(
                tenancyId: tenancyId,
                roomId: data.tenancy.roomId,
                canAdd: data.tenancy.status != TenancyStatus.archived,
              ),
```

- [ ] **Step 7: Analyze and run the full test suite**

Run:

```bash
flutter analyze
flutter test
```

Expected: No issues found; all tests pass. (`TenancyStatus` is already imported in that file via `../domain/models.dart`.)

- [ ] **Step 8: Commit**

```bash
git add lib/features/bills/presentation/widgets/tenancy_bills_section.dart lib/features/rooms/presentation/tenant_detail_screen.dart test/helpers/fake_bills_repository.dart test/features/bills/tenancy_bills_section_test.dart
git commit -m "feat(app): tenancy bill history section on tenant detail"
```

---

### Task 3: AddChargeScreen + route

**Files:**

- Create: `app/test/features/bills/add_charge_screen_test.dart`
- Create: `app/lib/features/bills/presentation/add_charge_screen.dart`
- Modify: `app/lib/core/router/app_router.dart` (tenancy route block, currently lines ~463–488)

**Interfaces:**

- Consumes: `BillsRepository.createCharge` (Task 1); `tenancyBillsProvider` (Task 1); `ownerBillsProvider` (existing); `dashboardSummaryProvider` (`features/dashboard/application/dashboard_providers.dart`); `LabeledTextField` (`core/widgets/labeled_text_field.dart`); `Haptics` (`core/utils/haptics.dart`); `FakeBillsRepository`/`makeBill` (Task 2).
- Produces: `AddChargeScreen({required String tenancyId})`; route `add-charge` nested under `/o/rooms/room/:roomId/tenancy/:tenancyId` (the target of Task 2's button).

- [ ] **Step 1: Write the failing widget test**

Create `app/test/features/bills/add_charge_screen_test.dart`:

```dart
import 'package:boarding_house/features/bills/data/bills_repository.dart';
import 'package:boarding_house/features/bills/presentation/add_charge_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/fake_bills_repository.dart';

Widget _wrap(FakeBillsRepository fake) {
  final router = GoRouter(
    initialLocation: '/charge',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(body: Text('home')),
        routes: [
          GoRoute(
            path: 'charge',
            builder: (_, __) => const AddChargeScreen(tenancyId: 't1'),
          ),
        ],
      ),
    ],
  );
  return ProviderScope(
    overrides: [billsRepositoryProvider.overrideWithValue(fake)],
    child: MaterialApp.router(routerConfig: router),
  );
}

void main() {
  testWidgets('validates required fields and does not call the API',
      (tester) async {
    final fake = FakeBillsRepository();
    await tester.pumpWidget(_wrap(fake));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Add charge'));
    await tester.pumpAndSettle();

    expect(find.text('Description is required'), findsOneWidget);
    expect(find.text('Enter a valid amount'), findsOneWidget);
    expect(fake.createChargeCall, isNull);
  });

  testWidgets('rejects a non-positive or >2-decimal amount', (tester) async {
    final fake = FakeBillsRepository();
    await tester.pumpWidget(_wrap(fake));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'Electricity');
    await tester.enterText(find.byType(TextFormField).at(1), '10.999');
    await tester.tap(find.widgetWithText(FilledButton, 'Add charge'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid amount'), findsOneWidget);
    expect(fake.createChargeCall, isNull);
  });

  testWidgets('submits and pops on success', (tester) async {
    final fake = FakeBillsRepository();
    await tester.pumpWidget(_wrap(fake));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'Electricity');
    await tester.enterText(find.byType(TextFormField).at(1), '450.50');
    await tester.tap(find.widgetWithText(FilledButton, 'Add charge'));
    await tester.pumpAndSettle();

    expect(fake.createChargeCall, isNotNull);
    expect(fake.createChargeCall!.tenancyId, 't1');
    expect(fake.createChargeCall!.description, 'Electricity');
    expect(fake.createChargeCall!.amount, 450.50);
    expect(
      fake.createChargeCall!.dueDate,
      DateUtils.dateOnly(DateTime.now()),
    );
    expect(find.text('home'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `flutter test test/features/bills/add_charge_screen_test.dart`
Expected: FAIL — compile error, `add_charge_screen.dart` does not exist.

- [ ] **Step 3: Implement AddChargeScreen**

Create `app/lib/features/bills/presentation/add_charge_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../dashboard/application/dashboard_providers.dart';
import '../application/bills_providers.dart';
import '../data/bills_repository.dart';

/// Owner adds a one-off EXTRA charge (electricity, water, penalty, ...) to a
/// tenancy. The server rejects archived tenancies and locked rooms; those
/// errors surface in the inline error text.
class AddChargeScreen extends ConsumerStatefulWidget {
  const AddChargeScreen({super.key, required this.tenancyId});

  final String tenancyId;

  @override
  ConsumerState<AddChargeScreen> createState() => _AddChargeScreenState();
}

class _AddChargeScreenState extends ConsumerState<AddChargeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _description = TextEditingController();
  final _amount = TextEditingController();
  DateTime _dueDate = DateUtils.dateOnly(DateTime.now());
  bool _saving = false;
  String? _error;

  /// Matches the backend's maxDecimalPlaces: 2 validation.
  static final _amountPattern = RegExp(r'^\d+(\.\d{1,2})?$');

  @override
  void dispose() {
    _description.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: today.subtract(const Duration(days: 365)),
      lastDate: today.add(const Duration(days: 730)),
    );
    if (picked != null && mounted) {
      setState(() => _dueDate = DateUtils.dateOnly(picked));
    }
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(billsRepositoryProvider).createCharge(
            widget.tenancyId,
            description: _description.text.trim(),
            amount: double.parse(_amount.text.trim()),
            dueDate: _dueDate,
          );
      ref.invalidate(tenancyBillsProvider(widget.tenancyId));
      ref.invalidate(ownerBillsProvider);
      ref.invalidate(dashboardSummaryProvider);
      if (mounted) {
        Haptics.success();
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        Haptics.warning();
        setState(() {
          _saving = false;
          _error = apiErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      appBar: AppBar(title: const Text('Add charge')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LabeledTextField(
                  label: 'Description',
                  controller: _description,
                  hint: 'Electricity — May 2026',
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Description is required'
                      : null,
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: 'Amount (₱)',
                  controller: _amount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _save(),
                  validator: (v) {
                    final text = v?.trim() ?? '';
                    final n = double.tryParse(text);
                    if (n == null || n <= 0 || !_amountPattern.hasMatch(text)) {
                      return 'Enter a valid amount';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Due date',
                        style: Theme.of(context).textTheme.labelMedium),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: _pickDueDate,
                      borderRadius: BorderRadius.circular(8),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          suffixIcon: Icon(Icons.event_outlined),
                        ),
                        child: Text(
                          formatDate(_dueDate),
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium!
                        .copyWith(color: colors.danger),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Add charge'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `flutter test test/features/bills/add_charge_screen_test.dart`
Expected: PASS (3 tests).

- [ ] **Step 5: Register the route**

In `app/lib/core/router/app_router.dart`:

Add import (alphabetical with the other bills imports around line 11):

```dart
import '../../features/bills/presentation/add_charge_screen.dart';
```

In the `tenancy/:tenancyId` route's `routes:` list (after the `add-guest` route, before `guest/:guestId`), insert:

```dart
                        GoRoute(
                          path: 'add-charge',
                          pageBuilder: (context, state) => MaterialPage(
                            fullscreenDialog: true,
                            child: AddChargeScreen(
                              tenancyId: state.pathParameters['tenancyId']!,
                            ),
                          ),
                        ),
```

- [ ] **Step 6: Analyze and full test suite**

Run:

```bash
flutter analyze
flutter test
```

Expected: No issues found; all tests pass.

- [ ] **Step 7: Commit**

```bash
git add lib/features/bills/presentation/add_charge_screen.dart lib/core/router/app_router.dart test/features/bills/add_charge_screen_test.dart
git commit -m "feat(app): add-charge form for owner one-off charges"
```

---

### Task 4: Owner void action on BillDetailScreen

**Files:**

- Create: `app/test/features/bills/bill_detail_void_test.dart`
- Modify: `app/lib/features/bills/presentation/bill_detail_screen.dart`
- Modify: `app/lib/core/router/app_router.dart` (owner bill route, currently line ~349)

**Interfaces:**

- Consumes: `BillsRepository.voidBill` (Task 1); `tenancyBillsProvider` (Task 1); `pendingPaymentsProvider` (`features/payments/application/payments_providers.dart`); `dashboardSummaryProvider`; `Haptics`; `FakeBillsRepository`/`makeBill` (Task 2, incl. `billDetailResult`).
- Produces: `BillDetailScreen` gains `bool canVoid` (default `false`); owner route passes `canVoid: true`.

- [ ] **Step 1: Write the failing widget test**

Create `app/test/features/bills/bill_detail_void_test.dart`:

```dart
import 'package:boarding_house/features/bills/data/bills_repository.dart';
import 'package:boarding_house/features/bills/domain/models.dart';
import 'package:boarding_house/features/bills/presentation/bill_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/fake_bills_repository.dart';

Widget _wrap(FakeBillsRepository fake, {required bool canVoid}) {
  final router = GoRouter(
    initialLocation: '/bill',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(body: Text('home')),
        routes: [
          GoRoute(
            path: 'bill',
            builder: (_, __) => BillDetailScreen(
              billId: 'b1',
              canSubmitPayment: false,
              canVoid: canVoid,
            ),
          ),
        ],
      ),
    ],
  );
  return ProviderScope(
    overrides: [billsRepositoryProvider.overrideWithValue(fake)],
    child: MaterialApp.router(routerConfig: router),
  );
}

void main() {
  testWidgets('void action hidden when canVoid is false', (tester) async {
    await tester.pumpWidget(_wrap(FakeBillsRepository(), canVoid: false));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Void bill'), findsNothing);
  });

  testWidgets('void requires a reason, then calls the API and pops',
      (tester) async {
    final fake = FakeBillsRepository();
    await tester.pumpWidget(_wrap(fake, canVoid: true));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Void bill'));
    await tester.pumpAndSettle();

    // Confirm is disabled until a reason is typed.
    final voidButton = find.widgetWithText(FilledButton, 'Void bill');
    expect(tester.widget<FilledButton>(voidButton).onPressed, isNull);

    await tester.enterText(
        find.byType(TextField).last, 'Wrong amount — re-issuing');
    await tester.pumpAndSettle();
    await tester.tap(voidButton);
    await tester.pumpAndSettle();

    expect(fake.voidBillCall, isNotNull);
    expect(fake.voidBillCall!.billId, 'b1');
    expect(fake.voidBillCall!.reason, 'Wrong amount — re-issuing');
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('warns about accepted and pending payments', (tester) async {
    final fake = FakeBillsRepository()
      ..billDetailResult = makeBill(
        approvedTotal: 200,
        pendingTotal: 100,
        status: BillStatus.partial,
      );
    await tester.pumpWidget(_wrap(fake, canVoid: true));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Void bill'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('removes a paid bill'),
      findsOneWidget,
    );
    expect(
      find.textContaining('auto-rejected'),
      findsOneWidget,
    );
  });
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `flutter test test/features/bills/bill_detail_void_test.dart`
Expected: FAIL — `canVoid` is not a parameter of `BillDetailScreen`.

- [ ] **Step 3: Implement the void action**

In `app/lib/features/bills/presentation/bill_detail_screen.dart`:

**3a.** Add imports (with the existing relative imports):

```dart
import '../../../core/api/api_client.dart';
import '../../../core/utils/haptics.dart';
import '../../dashboard/application/dashboard_providers.dart';
import '../../payments/application/payments_providers.dart';
import '../data/bills_repository.dart';
```

**3b.** Extend the constructor and fields:

```dart
  const BillDetailScreen({
    super.key,
    required this.billId,
    this.canSubmitPayment = true,
    this.canVoid = false,
  });

  final String billId;

  /// Tenants can submit a payment from here; owners open the same screen to
  /// review and so see no submit action (the owner-wide bills drill-down).
  final bool canSubmitPayment;

  /// Owners can void (cancel) the bill; the reason is shown to the tenant.
  final bool canVoid;
```

**3c.** Add the void handler as a method on `BillDetailScreen`:

```dart
  Future<void> _voidBill(BuildContext context, WidgetRef ref, Bill bill) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _VoidBillDialog(bill: bill),
    );
    if (reason == null || !context.mounted) return;
    Haptics.warning();
    try {
      await ref.read(billsRepositoryProvider).voidBill(billId, reason: reason);
      ref.invalidate(billDetailProvider(billId));
      ref.invalidate(tenancyBillsProvider);
      ref.invalidate(ownerBillsProvider);
      ref.invalidate(pendingPaymentsProvider);
      ref.invalidate(dashboardSummaryProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Bill voided')));
        context.pop();
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
  }
```

**3d.** Wire the AppBar action. Replace `appBar: AppBar(title: const Text('Bill')),` with:

```dart
      appBar: AppBar(
        title: const Text('Bill'),
        actions: [
          if (canVoid && bill.valueOrNull != null)
            IconButton(
              tooltip: 'Void bill',
              icon: const Icon(Icons.block_outlined),
              onPressed: () => _voidBill(context, ref, bill.valueOrNull!),
            ),
        ],
      ),
```

(`bill` here is the watched `AsyncValue<Bill>` from the first line of `build`.)

**3e.** Add the dialog at the end of the file:

```dart
/// Confirm-void dialog: requires a reason (relayed to the tenant) and warns
/// contextually when accepted or pending payments exist. Returns the trimmed
/// reason via Navigator.pop, or null on cancel.
class _VoidBillDialog extends StatefulWidget {
  const _VoidBillDialog({required this.bill});

  final Bill bill;

  @override
  State<_VoidBillDialog> createState() => _VoidBillDialogState();
}

class _VoidBillDialogState extends State<_VoidBillDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Void this bill?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'The bill is removed from the tenant\'s bills and statements. '
            'This cannot be undone.',
          ),
          if (widget.bill.approvedTotal > 0) ...[
            const SizedBox(height: 12),
            _WarningRow(
              color: colors.danger,
              text: 'This bill has accepted payments. Voiding removes a '
                  'paid bill from the tenant\'s ledger and statements.',
            ),
          ],
          if (widget.bill.pendingTotal > 0) ...[
            const SizedBox(height: 12),
            _WarningRow(
              color: colors.warning,
              text: 'Pending payment submissions are auto-rejected and '
                  'the tenant is notified.',
            ),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: _reason,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Reason (shown to the tenant)',
              hintText: 'Wrong amount — re-issued as a corrected bill.',
              hintStyle: theme.textTheme.bodyMedium!
                  .copyWith(color: colors.textSecondary),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: colors.danger),
          onPressed: _reason.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, _reason.text.trim()),
          child: const Text('Void bill'),
        ),
      ],
    );
  }
}

class _WarningRow extends StatelessWidget {
  const _WarningRow({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.error_outline, size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style:
                Theme.of(context).textTheme.bodySmall!.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `flutter test test/features/bills/bill_detail_void_test.dart`
Expected: PASS (3 tests).

- [ ] **Step 5: Enable void on the owner route**

In `app/lib/core/router/app_router.dart`, in the owner bills branch (`/o/bills` → `bill/:billId`, currently line ~349), change:

```dart
                    child: BillDetailScreen(
                      billId: state.pathParameters['billId']!,
                      canSubmitPayment: false,
                    ),
```

to:

```dart
                    child: BillDetailScreen(
                      billId: state.pathParameters['billId']!,
                      canSubmitPayment: false,
                      canVoid: true,
                    ),
```

- [ ] **Step 6: Analyze and full test suite**

Run:

```bash
flutter analyze
flutter test
```

Expected: No issues found; all tests pass.

- [ ] **Step 7: Commit**

```bash
git add lib/features/bills/presentation/bill_detail_screen.dart lib/core/router/app_router.dart test/features/bills/bill_detail_void_test.dart
git commit -m "feat(app): owner void action on bill detail"
```

---

### Task 5: End-to-end verification on device

**Files:** none (verification only).

**Interfaces:**

- Consumes: everything from Tasks 1–4; the running backend (`backend/`, port 3001); the USB-attached Android device.

- [ ] **Step 1: Static gates**

Run (from `app/`):

```bash
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
```

Expected: no codegen diffs, No issues found, all tests pass.

- [ ] **Step 2: Start the backend and connect the device**

```bash
# from backend/ (in a separate terminal): npm run start:dev
adb devices          # device must be listed
adb reverse tcp:3001 tcp:3001
```

- [ ] **Step 3: Run the app on the device**

```bash
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:3001
```

- [ ] **Step 4: Manual smoke checklist (owner + tenant accounts)**

As **owner**: Rooms → a room → a tenancy → verify the **Bills** section renders between Guests and Statement of account.

1. Tap **Add charge** → submit "Electricity — test", 450.50, due today → returns to tenant detail, new bill appears in the section.
2. Verify the charge also appears in `/o/bills` (Bills tab) as an Unpaid "Other charge".
3. As **tenant** (same tenancy): `/t/bills` shows the new charge.
4. As tenant: submit a payment against the charge (any amount + proof photo).
5. As owner: open the bill from the Bills section → **Void bill** → confirm the pending-payment warning shows → enter a reason → void. Expect: SnackBar, pop back, bill gone from tenant detail section and `/o/bills`; owner Payments queue no longer shows the submission.
6. As tenant: bill gone from `/t/bills`; a "Payment rejected" notification arrived (reason mentions the void).
7. As owner: open an **archived** tenancy (if one exists) → Bills section shows no Add charge button.

- [ ] **Step 5: Report results**

Paste analyze/test output and note any smoke-check deviations. Fix or file follow-ups before calling the feature done.
