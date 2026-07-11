// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'house_rules_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$houseRulesHash() => r'4b2f9a6d31c8e05b7a9f2d64c1e83a507bd9e214';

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

/// A house's rules in display order (owner management screen).
///
/// Copied from [houseRules].
@ProviderFor(houseRules)
const houseRulesProvider = HouseRulesFamily();

/// A house's rules in display order (owner management screen).
///
/// Copied from [houseRules].
class HouseRulesFamily extends Family<AsyncValue<List<HouseRule>>> {
  /// A house's rules in display order (owner management screen).
  ///
  /// Copied from [houseRules].
  const HouseRulesFamily();

  /// A house's rules in display order (owner management screen).
  ///
  /// Copied from [houseRules].
  HouseRulesProvider call(String houseId) {
    return HouseRulesProvider(houseId);
  }

  @override
  HouseRulesProvider getProviderOverride(
    covariant HouseRulesProvider provider,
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
  String? get name => r'houseRulesProvider';
}

/// A house's rules in display order (owner management screen).
///
/// Copied from [houseRules].
class HouseRulesProvider extends AutoDisposeFutureProvider<List<HouseRule>> {
  /// A house's rules in display order (owner management screen).
  ///
  /// Copied from [houseRules].
  HouseRulesProvider(String houseId)
    : this._internal(
        (ref) => houseRules(ref as HouseRulesRef, houseId),
        from: houseRulesProvider,
        name: r'houseRulesProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$houseRulesHash,
        dependencies: HouseRulesFamily._dependencies,
        allTransitiveDependencies: HouseRulesFamily._allTransitiveDependencies,
        houseId: houseId,
      );

  HouseRulesProvider._internal(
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
    FutureOr<List<HouseRule>> Function(HouseRulesRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: HouseRulesProvider._internal(
        (ref) => create(ref as HouseRulesRef),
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
  AutoDisposeFutureProviderElement<List<HouseRule>> createElement() {
    return _HouseRulesProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is HouseRulesProvider && other.houseId == houseId;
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
mixin HouseRulesRef on AutoDisposeFutureProviderRef<List<HouseRule>> {
  /// The parameter `houseId` of this provider.
  String get houseId;
}

class _HouseRulesProviderElement
    extends AutoDisposeFutureProviderElement<List<HouseRule>>
    with HouseRulesRef {
  _HouseRulesProviderElement(super.provider);

  @override
  String get houseId => (origin as HouseRulesProvider).houseId;
}

String _$tenantHouseRulesHash() => r'8d05c7e2f4a1b3968d20cf5e6a417b90c3d8e6a2';

/// The rules behind the tenant's active tenancy + acknowledgement state.
///
/// Copied from [tenantHouseRules].
@ProviderFor(tenantHouseRules)
final tenantHouseRulesProvider =
    AutoDisposeFutureProvider<TenantHouseRules>.internal(
  tenantHouseRules,
  name: r'tenantHouseRulesProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$tenantHouseRulesHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef TenantHouseRulesRef = AutoDisposeFutureProviderRef<TenantHouseRules>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
