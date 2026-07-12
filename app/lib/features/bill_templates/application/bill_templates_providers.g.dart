// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'bill_templates_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$houseBillTemplatesHash() =>
    r'a3f7c19e2d5b48096ae1f4c72d8b3e5019c4a7f2';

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

/// A house's recurring charge templates (owner management screen).
///
/// Copied from [houseBillTemplates].
@ProviderFor(houseBillTemplates)
const houseBillTemplatesProvider = HouseBillTemplatesFamily();

/// A house's recurring charge templates (owner management screen).
///
/// Copied from [houseBillTemplates].
class HouseBillTemplatesFamily extends Family<AsyncValue<List<BillTemplate>>> {
  /// A house's recurring charge templates (owner management screen).
  ///
  /// Copied from [houseBillTemplates].
  const HouseBillTemplatesFamily();

  /// A house's recurring charge templates (owner management screen).
  ///
  /// Copied from [houseBillTemplates].
  HouseBillTemplatesProvider call(String houseId) {
    return HouseBillTemplatesProvider(houseId);
  }

  @override
  HouseBillTemplatesProvider getProviderOverride(
    covariant HouseBillTemplatesProvider provider,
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
  String? get name => r'houseBillTemplatesProvider';
}

/// A house's recurring charge templates (owner management screen).
///
/// Copied from [houseBillTemplates].
class HouseBillTemplatesProvider
    extends AutoDisposeFutureProvider<List<BillTemplate>> {
  /// A house's recurring charge templates (owner management screen).
  ///
  /// Copied from [houseBillTemplates].
  HouseBillTemplatesProvider(String houseId)
    : this._internal(
        (ref) => houseBillTemplates(ref as HouseBillTemplatesRef, houseId),
        from: houseBillTemplatesProvider,
        name: r'houseBillTemplatesProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$houseBillTemplatesHash,
        dependencies: HouseBillTemplatesFamily._dependencies,
        allTransitiveDependencies:
            HouseBillTemplatesFamily._allTransitiveDependencies,
        houseId: houseId,
      );

  HouseBillTemplatesProvider._internal(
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
    FutureOr<List<BillTemplate>> Function(HouseBillTemplatesRef provider)
    create,
  ) {
    return ProviderOverride(
      origin: this,
      override: HouseBillTemplatesProvider._internal(
        (ref) => create(ref as HouseBillTemplatesRef),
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
  AutoDisposeFutureProviderElement<List<BillTemplate>> createElement() {
    return _HouseBillTemplatesProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is HouseBillTemplatesProvider && other.houseId == houseId;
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
mixin HouseBillTemplatesRef
    on AutoDisposeFutureProviderRef<List<BillTemplate>> {
  /// The parameter `houseId` of this provider.
  String get houseId;
}

class _HouseBillTemplatesProviderElement
    extends AutoDisposeFutureProviderElement<List<BillTemplate>>
    with HouseBillTemplatesRef {
  _HouseBillTemplatesProviderElement(super.provider);

  @override
  String get houseId => (origin as HouseBillTemplatesProvider).houseId;
}

String _$houseActiveTenanciesHash() =>
    r'6b1e8d4f0a7c25913dfe6b2a58c0d94e1f7a3b6c';

/// The house's ACTIVE tenancies, for the create/edit form's scope picker.
///
/// Copied from [houseActiveTenancies].
@ProviderFor(houseActiveTenancies)
const houseActiveTenanciesProvider = HouseActiveTenanciesFamily();

/// The house's ACTIVE tenancies, for the create/edit form's scope picker.
///
/// Copied from [houseActiveTenancies].
class HouseActiveTenanciesFamily
    extends Family<AsyncValue<List<HouseTenancyOption>>> {
  /// The house's ACTIVE tenancies, for the create/edit form's scope picker.
  ///
  /// Copied from [houseActiveTenancies].
  const HouseActiveTenanciesFamily();

  /// The house's ACTIVE tenancies, for the create/edit form's scope picker.
  ///
  /// Copied from [houseActiveTenancies].
  HouseActiveTenanciesProvider call(String houseId) {
    return HouseActiveTenanciesProvider(houseId);
  }

  @override
  HouseActiveTenanciesProvider getProviderOverride(
    covariant HouseActiveTenanciesProvider provider,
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
  String? get name => r'houseActiveTenanciesProvider';
}

/// The house's ACTIVE tenancies, for the create/edit form's scope picker.
///
/// Copied from [houseActiveTenancies].
class HouseActiveTenanciesProvider
    extends AutoDisposeFutureProvider<List<HouseTenancyOption>> {
  /// The house's ACTIVE tenancies, for the create/edit form's scope picker.
  ///
  /// Copied from [houseActiveTenancies].
  HouseActiveTenanciesProvider(String houseId)
    : this._internal(
        (ref) => houseActiveTenancies(ref as HouseActiveTenanciesRef, houseId),
        from: houseActiveTenanciesProvider,
        name: r'houseActiveTenanciesProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$houseActiveTenanciesHash,
        dependencies: HouseActiveTenanciesFamily._dependencies,
        allTransitiveDependencies:
            HouseActiveTenanciesFamily._allTransitiveDependencies,
        houseId: houseId,
      );

  HouseActiveTenanciesProvider._internal(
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
    FutureOr<List<HouseTenancyOption>> Function(
      HouseActiveTenanciesRef provider,
    )
    create,
  ) {
    return ProviderOverride(
      origin: this,
      override: HouseActiveTenanciesProvider._internal(
        (ref) => create(ref as HouseActiveTenanciesRef),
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
  AutoDisposeFutureProviderElement<List<HouseTenancyOption>> createElement() {
    return _HouseActiveTenanciesProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is HouseActiveTenanciesProvider && other.houseId == houseId;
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
mixin HouseActiveTenanciesRef
    on AutoDisposeFutureProviderRef<List<HouseTenancyOption>> {
  /// The parameter `houseId` of this provider.
  String get houseId;
}

class _HouseActiveTenanciesProviderElement
    extends AutoDisposeFutureProviderElement<List<HouseTenancyOption>>
    with HouseActiveTenanciesRef {
  _HouseActiveTenanciesProviderElement(super.provider);

  @override
  String get houseId => (origin as HouseActiveTenanciesProvider).houseId;
}

// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
