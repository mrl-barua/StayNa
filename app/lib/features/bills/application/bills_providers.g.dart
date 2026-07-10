// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'bills_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$myBillsHash() => r'2fdc1a4b7f6e5d3c2b1a09877e6f5a4b3c2d1e0f';

/// Cursor-paginated feed of the logged-in tenant's bills, newest due date
/// first (the payment-history pattern). Pull-to-refresh re-runs [build];
/// the load-more affordance calls [loadMore].
///
/// Copied from [MyBills].
@ProviderFor(MyBills)
final myBillsProvider =
    AutoDisposeAsyncNotifierProvider<MyBills, CursorPageState<Bill>>.internal(
      MyBills.new,
      name: r'myBillsProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$myBillsHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

typedef _$MyBills = AutoDisposeAsyncNotifier<CursorPageState<Bill>>;
String _$billDetailHash() => r'21b6fb54f053f3dcff9b52a4cd226d82b8f90f57';

/// Copied from Dart SDK
class _SystemHash {
  _SystemHash._();

  static int combine(int hash, int value) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + value);
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x0007ffff & hash) << 10));
    return hash ^ (hash >> 6);
  }

  static int finish(int hash) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x03ffffff & hash) << 3));
    // ignore: parameter_assignments
    hash = hash ^ (hash >> 11);
    return 0x1fffffff & (hash + ((0x00003fff & hash) << 15));
  }
}

/// See also [billDetail].
@ProviderFor(billDetail)
const billDetailProvider = BillDetailFamily();

/// See also [billDetail].
class BillDetailFamily extends Family<AsyncValue<Bill>> {
  /// See also [billDetail].
  const BillDetailFamily();

  /// See also [billDetail].
  BillDetailProvider call(String billId) {
    return BillDetailProvider(billId);
  }

  @override
  BillDetailProvider getProviderOverride(
    covariant BillDetailProvider provider,
  ) {
    return call(provider.billId);
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'billDetailProvider';
}

/// See also [billDetail].
class BillDetailProvider extends AutoDisposeFutureProvider<Bill> {
  /// See also [billDetail].
  BillDetailProvider(String billId)
    : this._internal(
        (ref) => billDetail(ref as BillDetailRef, billId),
        from: billDetailProvider,
        name: r'billDetailProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$billDetailHash,
        dependencies: BillDetailFamily._dependencies,
        allTransitiveDependencies: BillDetailFamily._allTransitiveDependencies,
        billId: billId,
      );

  BillDetailProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.billId,
  }) : super.internal();

  final String billId;

  @override
  Override overrideWith(
    FutureOr<Bill> Function(BillDetailRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: BillDetailProvider._internal(
        (ref) => create(ref as BillDetailRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        billId: billId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<Bill> createElement() {
    return _BillDetailProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is BillDetailProvider && other.billId == billId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, billId.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin BillDetailRef on AutoDisposeFutureProviderRef<Bill> {
  /// The parameter `billId` of this provider.
  String get billId;
}

class _BillDetailProviderElement extends AutoDisposeFutureProviderElement<Bill>
    with BillDetailRef {
  _BillDetailProviderElement(super.provider);

  @override
  String get billId => (origin as BillDetailProvider).billId;
}

String _$tenancyBillsHash() => r'aa39b6062f932e1e8d23b087f2a0bd9b9438897a';

/// Owner: one tenancy's bill history, newest due date first. Feeds the
/// Bills section on the tenant detail screen.
///
/// Copied from [tenancyBills].
@ProviderFor(tenancyBills)
const tenancyBillsProvider = TenancyBillsFamily();

/// Owner: one tenancy's bill history, newest due date first. Feeds the
/// Bills section on the tenant detail screen.
///
/// Copied from [tenancyBills].
class TenancyBillsFamily extends Family<AsyncValue<List<Bill>>> {
  /// Owner: one tenancy's bill history, newest due date first. Feeds the
  /// Bills section on the tenant detail screen.
  ///
  /// Copied from [tenancyBills].
  const TenancyBillsFamily();

  /// Owner: one tenancy's bill history, newest due date first. Feeds the
  /// Bills section on the tenant detail screen.
  ///
  /// Copied from [tenancyBills].
  TenancyBillsProvider call(String tenancyId) {
    return TenancyBillsProvider(tenancyId);
  }

  @override
  TenancyBillsProvider getProviderOverride(
    covariant TenancyBillsProvider provider,
  ) {
    return call(provider.tenancyId);
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'tenancyBillsProvider';
}

/// Owner: one tenancy's bill history, newest due date first. Feeds the
/// Bills section on the tenant detail screen.
///
/// Copied from [tenancyBills].
class TenancyBillsProvider extends AutoDisposeFutureProvider<List<Bill>> {
  /// Owner: one tenancy's bill history, newest due date first. Feeds the
  /// Bills section on the tenant detail screen.
  ///
  /// Copied from [tenancyBills].
  TenancyBillsProvider(String tenancyId)
    : this._internal(
        (ref) => tenancyBills(ref as TenancyBillsRef, tenancyId),
        from: tenancyBillsProvider,
        name: r'tenancyBillsProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$tenancyBillsHash,
        dependencies: TenancyBillsFamily._dependencies,
        allTransitiveDependencies:
            TenancyBillsFamily._allTransitiveDependencies,
        tenancyId: tenancyId,
      );

  TenancyBillsProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.tenancyId,
  }) : super.internal();

  final String tenancyId;

  @override
  Override overrideWith(
    FutureOr<List<Bill>> Function(TenancyBillsRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: TenancyBillsProvider._internal(
        (ref) => create(ref as TenancyBillsRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        tenancyId: tenancyId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<Bill>> createElement() {
    return _TenancyBillsProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is TenancyBillsProvider && other.tenancyId == tenancyId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, tenancyId.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin TenancyBillsRef on AutoDisposeFutureProviderRef<List<Bill>> {
  /// The parameter `tenancyId` of this provider.
  String get tenancyId;
}

class _TenancyBillsProviderElement
    extends AutoDisposeFutureProviderElement<List<Bill>>
    with TenancyBillsRef {
  _TenancyBillsProviderElement(super.provider);

  @override
  String get tenancyId => (origin as TenancyBillsProvider).tenancyId;
}

String _$ownerBillsHash() => r'8a1b2c3d4e5f60718293a4b5c6d7e8f901234567';

abstract class _$OwnerBills
    extends BuildlessAutoDisposeAsyncNotifier<CursorPageState<OwnerBill>> {
  late final BillStatus? status;

  FutureOr<CursorPageState<OwnerBill>> build({BillStatus? status});
}

/// Cursor-paginated feed of bills across all the owner's tenancies, keyed by
/// the optional derived [status] filter (server-side; the client-side name
/// search on the screen composes over the loaded pages).
///
/// Copied from [OwnerBills].
@ProviderFor(OwnerBills)
const ownerBillsProvider = OwnerBillsFamily();

/// Cursor-paginated feed of bills across all the owner's tenancies, keyed by
/// the optional derived [status] filter (server-side; the client-side name
/// search on the screen composes over the loaded pages).
///
/// Copied from [OwnerBills].
class OwnerBillsFamily extends Family<AsyncValue<CursorPageState<OwnerBill>>> {
  /// Cursor-paginated feed of bills across all the owner's tenancies, keyed by
  /// the optional derived [status] filter (server-side; the client-side name
  /// search on the screen composes over the loaded pages).
  ///
  /// Copied from [OwnerBills].
  const OwnerBillsFamily();

  /// Cursor-paginated feed of bills across all the owner's tenancies, keyed by
  /// the optional derived [status] filter (server-side; the client-side name
  /// search on the screen composes over the loaded pages).
  ///
  /// Copied from [OwnerBills].
  OwnerBillsProvider call({BillStatus? status}) {
    return OwnerBillsProvider(status: status);
  }

  @override
  OwnerBillsProvider getProviderOverride(
    covariant OwnerBillsProvider provider,
  ) {
    return call(status: provider.status);
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'ownerBillsProvider';
}

/// Cursor-paginated feed of bills across all the owner's tenancies, keyed by
/// the optional derived [status] filter (server-side; the client-side name
/// search on the screen composes over the loaded pages).
///
/// Copied from [OwnerBills].
class OwnerBillsProvider
    extends
        AutoDisposeAsyncNotifierProviderImpl<
          OwnerBills,
          CursorPageState<OwnerBill>
        > {
  /// Cursor-paginated feed of bills across all the owner's tenancies, keyed by
  /// the optional derived [status] filter (server-side; the client-side name
  /// search on the screen composes over the loaded pages).
  ///
  /// Copied from [OwnerBills].
  OwnerBillsProvider({BillStatus? status})
    : this._internal(
        () => OwnerBills()..status = status,
        from: ownerBillsProvider,
        name: r'ownerBillsProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$ownerBillsHash,
        dependencies: OwnerBillsFamily._dependencies,
        allTransitiveDependencies: OwnerBillsFamily._allTransitiveDependencies,
        status: status,
      );

  OwnerBillsProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.status,
  }) : super.internal();

  final BillStatus? status;

  @override
  FutureOr<CursorPageState<OwnerBill>> runNotifierBuild(
    covariant OwnerBills notifier,
  ) {
    return notifier.build(status: status);
  }

  @override
  Override overrideWith(OwnerBills Function() create) {
    return ProviderOverride(
      origin: this,
      override: OwnerBillsProvider._internal(
        () => create()..status = status,
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        status: status,
      ),
    );
  }

  @override
  AutoDisposeAsyncNotifierProviderElement<OwnerBills, CursorPageState<OwnerBill>>
  createElement() {
    return _OwnerBillsProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is OwnerBillsProvider && other.status == status;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, status.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin OwnerBillsRef
    on AutoDisposeAsyncNotifierProviderRef<CursorPageState<OwnerBill>> {
  /// The parameter `status` of this provider.
  BillStatus? get status;
}

class _OwnerBillsProviderElement
    extends
        AutoDisposeAsyncNotifierProviderElement<
          OwnerBills,
          CursorPageState<OwnerBill>
        >
    with OwnerBillsRef {
  _OwnerBillsProviderElement(super.provider);

  @override
  BillStatus? get status => (origin as OwnerBillsProvider).status;
}

// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
