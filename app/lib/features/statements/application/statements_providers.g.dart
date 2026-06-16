// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'statements_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$statementHash() => r'003cdc4b1008995e61b27c8a657a94a7254e8d4e';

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

/// A tenancy's Statement of Account for [from]/[to] (YYYY-MM-DD or null for the
/// backend default: move-in → today). Null dates seed the picker from the
/// response's period on first load.
///
/// Copied from [statement].
@ProviderFor(statement)
const statementProvider = StatementFamily();

/// A tenancy's Statement of Account for [from]/[to] (YYYY-MM-DD or null for the
/// backend default: move-in → today). Null dates seed the picker from the
/// response's period on first load.
///
/// Copied from [statement].
class StatementFamily extends Family<AsyncValue<Statement>> {
  /// A tenancy's Statement of Account for [from]/[to] (YYYY-MM-DD or null for the
  /// backend default: move-in → today). Null dates seed the picker from the
  /// response's period on first load.
  ///
  /// Copied from [statement].
  const StatementFamily();

  /// A tenancy's Statement of Account for [from]/[to] (YYYY-MM-DD or null for the
  /// backend default: move-in → today). Null dates seed the picker from the
  /// response's period on first load.
  ///
  /// Copied from [statement].
  StatementProvider call(String tenancyId, {String? from, String? to}) {
    return StatementProvider(tenancyId, from: from, to: to);
  }

  @override
  StatementProvider getProviderOverride(covariant StatementProvider provider) {
    return call(provider.tenancyId, from: provider.from, to: provider.to);
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'statementProvider';
}

/// A tenancy's Statement of Account for [from]/[to] (YYYY-MM-DD or null for the
/// backend default: move-in → today). Null dates seed the picker from the
/// response's period on first load.
///
/// Copied from [statement].
class StatementProvider extends AutoDisposeFutureProvider<Statement> {
  /// A tenancy's Statement of Account for [from]/[to] (YYYY-MM-DD or null for the
  /// backend default: move-in → today). Null dates seed the picker from the
  /// response's period on first load.
  ///
  /// Copied from [statement].
  StatementProvider(String tenancyId, {String? from, String? to})
    : this._internal(
        (ref) => statement(ref as StatementRef, tenancyId, from: from, to: to),
        from: statementProvider,
        name: r'statementProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$statementHash,
        dependencies: StatementFamily._dependencies,
        allTransitiveDependencies: StatementFamily._allTransitiveDependencies,
        tenancyId: tenancyId,
        from: from,
        to: to,
      );

  StatementProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.tenancyId,
    required this.from,
    required this.to,
  }) : super.internal();

  final String tenancyId;
  final String? from;
  final String? to;

  @override
  Override overrideWith(
    FutureOr<Statement> Function(StatementRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: StatementProvider._internal(
        (ref) => create(ref as StatementRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        tenancyId: tenancyId,
        from: from,
        to: to,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<Statement> createElement() {
    return _StatementProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is StatementProvider &&
        other.tenancyId == tenancyId &&
        other.from == from &&
        other.to == to;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, tenancyId.hashCode);
    hash = _SystemHash.combine(hash, from.hashCode);
    hash = _SystemHash.combine(hash, to.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin StatementRef on AutoDisposeFutureProviderRef<Statement> {
  /// The parameter `tenancyId` of this provider.
  String get tenancyId;

  /// The parameter `from` of this provider.
  String? get from;

  /// The parameter `to` of this provider.
  String? get to;
}

class _StatementProviderElement
    extends AutoDisposeFutureProviderElement<Statement>
    with StatementRef {
  _StatementProviderElement(super.provider);

  @override
  String get tenancyId => (origin as StatementProvider).tenancyId;
  @override
  String? get from => (origin as StatementProvider).from;
  @override
  String? get to => (origin as StatementProvider).to;
}

// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
