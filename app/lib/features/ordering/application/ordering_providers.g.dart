// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ordering_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$ownerCatalogHash() => r'ed9b58a58ed1850b01abf0a874d075b87242891d';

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

/// See also [ownerCatalog].
@ProviderFor(ownerCatalog)
const ownerCatalogProvider = OwnerCatalogFamily();

/// See also [ownerCatalog].
class OwnerCatalogFamily extends Family<AsyncValue<List<CatalogItem>>> {
  /// See also [ownerCatalog].
  const OwnerCatalogFamily();

  /// See also [ownerCatalog].
  OwnerCatalogProvider call(String houseId) {
    return OwnerCatalogProvider(houseId);
  }

  @override
  OwnerCatalogProvider getProviderOverride(
    covariant OwnerCatalogProvider provider,
  ) {
    return call(provider.houseId);
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'ownerCatalogProvider';
}

/// See also [ownerCatalog].
class OwnerCatalogProvider
    extends AutoDisposeFutureProvider<List<CatalogItem>> {
  /// See also [ownerCatalog].
  OwnerCatalogProvider(String houseId)
    : this._internal(
        (ref) => ownerCatalog(ref as OwnerCatalogRef, houseId),
        from: ownerCatalogProvider,
        name: r'ownerCatalogProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$ownerCatalogHash,
        dependencies: OwnerCatalogFamily._dependencies,
        allTransitiveDependencies:
            OwnerCatalogFamily._allTransitiveDependencies,
        houseId: houseId,
      );

  OwnerCatalogProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.houseId,
  }) : super.internal();

  final String houseId;

  @override
  Override overrideWith(
    FutureOr<List<CatalogItem>> Function(OwnerCatalogRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: OwnerCatalogProvider._internal(
        (ref) => create(ref as OwnerCatalogRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        houseId: houseId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<CatalogItem>> createElement() {
    return _OwnerCatalogProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is OwnerCatalogProvider && other.houseId == houseId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, houseId.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin OwnerCatalogRef on AutoDisposeFutureProviderRef<List<CatalogItem>> {
  /// The parameter `houseId` of this provider.
  String get houseId;
}

class _OwnerCatalogProviderElement
    extends AutoDisposeFutureProviderElement<List<CatalogItem>>
    with OwnerCatalogRef {
  _OwnerCatalogProviderElement(super.provider);

  @override
  String get houseId => (origin as OwnerCatalogProvider).houseId;
}

String _$ownerOrdersHash() => r'6716cef2c8daed693c8c6ae76fdd31df1fd49de7';

/// See also [ownerOrders].
@ProviderFor(ownerOrders)
const ownerOrdersProvider = OwnerOrdersFamily();

/// See also [ownerOrders].
class OwnerOrdersFamily extends Family<AsyncValue<List<Order>>> {
  /// See also [ownerOrders].
  const OwnerOrdersFamily();

  /// See also [ownerOrders].
  OwnerOrdersProvider call(String houseId) {
    return OwnerOrdersProvider(houseId);
  }

  @override
  OwnerOrdersProvider getProviderOverride(
    covariant OwnerOrdersProvider provider,
  ) {
    return call(provider.houseId);
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'ownerOrdersProvider';
}

/// See also [ownerOrders].
class OwnerOrdersProvider extends AutoDisposeFutureProvider<List<Order>> {
  /// See also [ownerOrders].
  OwnerOrdersProvider(String houseId)
    : this._internal(
        (ref) => ownerOrders(ref as OwnerOrdersRef, houseId),
        from: ownerOrdersProvider,
        name: r'ownerOrdersProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$ownerOrdersHash,
        dependencies: OwnerOrdersFamily._dependencies,
        allTransitiveDependencies: OwnerOrdersFamily._allTransitiveDependencies,
        houseId: houseId,
      );

  OwnerOrdersProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.houseId,
  }) : super.internal();

  final String houseId;

  @override
  Override overrideWith(
    FutureOr<List<Order>> Function(OwnerOrdersRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: OwnerOrdersProvider._internal(
        (ref) => create(ref as OwnerOrdersRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        houseId: houseId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<Order>> createElement() {
    return _OwnerOrdersProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is OwnerOrdersProvider && other.houseId == houseId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, houseId.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin OwnerOrdersRef on AutoDisposeFutureProviderRef<List<Order>> {
  /// The parameter `houseId` of this provider.
  String get houseId;
}

class _OwnerOrdersProviderElement
    extends AutoDisposeFutureProviderElement<List<Order>>
    with OwnerOrdersRef {
  _OwnerOrdersProviderElement(super.provider);

  @override
  String get houseId => (origin as OwnerOrdersProvider).houseId;
}

String _$tenantCatalogHash() => r'2e13907a587a925bd570927438ef54ca98ea4a81';

/// See also [tenantCatalog].
@ProviderFor(tenantCatalog)
const tenantCatalogProvider = TenantCatalogFamily();

/// See also [tenantCatalog].
class TenantCatalogFamily extends Family<AsyncValue<List<CatalogItem>>> {
  /// See also [tenantCatalog].
  const TenantCatalogFamily();

  /// See also [tenantCatalog].
  TenantCatalogProvider call(String tenancyId) {
    return TenantCatalogProvider(tenancyId);
  }

  @override
  TenantCatalogProvider getProviderOverride(
    covariant TenantCatalogProvider provider,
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
  String? get name => r'tenantCatalogProvider';
}

/// See also [tenantCatalog].
class TenantCatalogProvider
    extends AutoDisposeFutureProvider<List<CatalogItem>> {
  /// See also [tenantCatalog].
  TenantCatalogProvider(String tenancyId)
    : this._internal(
        (ref) => tenantCatalog(ref as TenantCatalogRef, tenancyId),
        from: tenantCatalogProvider,
        name: r'tenantCatalogProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$tenantCatalogHash,
        dependencies: TenantCatalogFamily._dependencies,
        allTransitiveDependencies:
            TenantCatalogFamily._allTransitiveDependencies,
        tenancyId: tenancyId,
      );

  TenantCatalogProvider._internal(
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
    FutureOr<List<CatalogItem>> Function(TenantCatalogRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: TenantCatalogProvider._internal(
        (ref) => create(ref as TenantCatalogRef),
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
  AutoDisposeFutureProviderElement<List<CatalogItem>> createElement() {
    return _TenantCatalogProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is TenantCatalogProvider && other.tenancyId == tenancyId;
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
mixin TenantCatalogRef on AutoDisposeFutureProviderRef<List<CatalogItem>> {
  /// The parameter `tenancyId` of this provider.
  String get tenancyId;
}

class _TenantCatalogProviderElement
    extends AutoDisposeFutureProviderElement<List<CatalogItem>>
    with TenantCatalogRef {
  _TenantCatalogProviderElement(super.provider);

  @override
  String get tenancyId => (origin as TenantCatalogProvider).tenancyId;
}

String _$tenantOrdersHash() => r'1c506319b603b1d91d18c4b73b1cd5797d802bf6';

/// See also [tenantOrders].
@ProviderFor(tenantOrders)
const tenantOrdersProvider = TenantOrdersFamily();

/// See also [tenantOrders].
class TenantOrdersFamily extends Family<AsyncValue<List<Order>>> {
  /// See also [tenantOrders].
  const TenantOrdersFamily();

  /// See also [tenantOrders].
  TenantOrdersProvider call(String tenancyId) {
    return TenantOrdersProvider(tenancyId);
  }

  @override
  TenantOrdersProvider getProviderOverride(
    covariant TenantOrdersProvider provider,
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
  String? get name => r'tenantOrdersProvider';
}

/// See also [tenantOrders].
class TenantOrdersProvider extends AutoDisposeFutureProvider<List<Order>> {
  /// See also [tenantOrders].
  TenantOrdersProvider(String tenancyId)
    : this._internal(
        (ref) => tenantOrders(ref as TenantOrdersRef, tenancyId),
        from: tenantOrdersProvider,
        name: r'tenantOrdersProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$tenantOrdersHash,
        dependencies: TenantOrdersFamily._dependencies,
        allTransitiveDependencies:
            TenantOrdersFamily._allTransitiveDependencies,
        tenancyId: tenancyId,
      );

  TenantOrdersProvider._internal(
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
    FutureOr<List<Order>> Function(TenantOrdersRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: TenantOrdersProvider._internal(
        (ref) => create(ref as TenantOrdersRef),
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
  AutoDisposeFutureProviderElement<List<Order>> createElement() {
    return _TenantOrdersProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is TenantOrdersProvider && other.tenancyId == tenancyId;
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
mixin TenantOrdersRef on AutoDisposeFutureProviderRef<List<Order>> {
  /// The parameter `tenancyId` of this provider.
  String get tenancyId;
}

class _TenantOrdersProviderElement
    extends AutoDisposeFutureProviderElement<List<Order>>
    with TenantOrdersRef {
  _TenantOrdersProviderElement(super.provider);

  @override
  String get tenancyId => (origin as TenantOrdersProvider).tenancyId;
}

String _$orderCartHash() => r'9a83fdbb785d9de8f3d04bba8f7c332fdaa7e3d7';

abstract class _$OrderCart extends BuildlessAutoDisposeNotifier<CartState> {
  late final String tenancyId;

  CartState build(String tenancyId);
}

/// See also [OrderCart].
@ProviderFor(OrderCart)
const orderCartProvider = OrderCartFamily();

/// See also [OrderCart].
class OrderCartFamily extends Family<CartState> {
  /// See also [OrderCart].
  const OrderCartFamily();

  /// See also [OrderCart].
  OrderCartProvider call(String tenancyId) {
    return OrderCartProvider(tenancyId);
  }

  @override
  OrderCartProvider getProviderOverride(covariant OrderCartProvider provider) {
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
  String? get name => r'orderCartProvider';
}

/// See also [OrderCart].
class OrderCartProvider
    extends AutoDisposeNotifierProviderImpl<OrderCart, CartState> {
  /// See also [OrderCart].
  OrderCartProvider(String tenancyId)
    : this._internal(
        () => OrderCart()..tenancyId = tenancyId,
        from: orderCartProvider,
        name: r'orderCartProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$orderCartHash,
        dependencies: OrderCartFamily._dependencies,
        allTransitiveDependencies: OrderCartFamily._allTransitiveDependencies,
        tenancyId: tenancyId,
      );

  OrderCartProvider._internal(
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
  CartState runNotifierBuild(covariant OrderCart notifier) {
    return notifier.build(tenancyId);
  }

  @override
  Override overrideWith(OrderCart Function() create) {
    return ProviderOverride(
      origin: this,
      override: OrderCartProvider._internal(
        () => create()..tenancyId = tenancyId,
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
  AutoDisposeNotifierProviderElement<OrderCart, CartState> createElement() {
    return _OrderCartProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is OrderCartProvider && other.tenancyId == tenancyId;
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
mixin OrderCartRef on AutoDisposeNotifierProviderRef<CartState> {
  /// The parameter `tenancyId` of this provider.
  String get tenancyId;
}

class _OrderCartProviderElement
    extends AutoDisposeNotifierProviderElement<OrderCart, CartState>
    with OrderCartRef {
  _OrderCartProviderElement(super.provider);

  @override
  String get tenancyId => (origin as OrderCartProvider).tenancyId;
}

// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
