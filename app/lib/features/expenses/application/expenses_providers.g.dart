// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'expenses_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$houseExpensesHash() => r'9f2a4c6d8e0b1a3f5c7d9e0a1b2c3d4e5f6a7b8c';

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

abstract class _$HouseExpenses
    extends BuildlessAutoDisposeAsyncNotifier<CursorPageState<Expense>> {
  late final String houseId;
  late final ExpenseCategory? category;

  FutureOr<CursorPageState<Expense>> build(
    String houseId, {
    ExpenseCategory? category,
  });
}

/// Cursor-paginated feed of one house's expense log, newest incurred-date
/// first, optionally filtered by [category] (server-side). Pull-to-refresh
/// re-runs [build]; the load-more affordance calls [loadMore].
///
/// Copied from [HouseExpenses].
@ProviderFor(HouseExpenses)
const houseExpensesProvider = HouseExpensesFamily();

/// Cursor-paginated feed of one house's expense log, newest incurred-date
/// first, optionally filtered by [category] (server-side). Pull-to-refresh
/// re-runs [build]; the load-more affordance calls [loadMore].
///
/// Copied from [HouseExpenses].
class HouseExpensesFamily extends Family<AsyncValue<CursorPageState<Expense>>> {
  /// Cursor-paginated feed of one house's expense log, newest incurred-date
  /// first, optionally filtered by [category] (server-side). Pull-to-refresh
  /// re-runs [build]; the load-more affordance calls [loadMore].
  ///
  /// Copied from [HouseExpenses].
  const HouseExpensesFamily();

  /// Cursor-paginated feed of one house's expense log, newest incurred-date
  /// first, optionally filtered by [category] (server-side). Pull-to-refresh
  /// re-runs [build]; the load-more affordance calls [loadMore].
  ///
  /// Copied from [HouseExpenses].
  HouseExpensesProvider call(
    String houseId, {
    ExpenseCategory? category,
  }) {
    return HouseExpensesProvider(houseId, category: category);
  }

  @override
  HouseExpensesProvider getProviderOverride(
    covariant HouseExpensesProvider provider,
  ) {
    return call(provider.houseId, category: provider.category);
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'houseExpensesProvider';
}

/// Cursor-paginated feed of one house's expense log, newest incurred-date
/// first, optionally filtered by [category] (server-side). Pull-to-refresh
/// re-runs [build]; the load-more affordance calls [loadMore].
///
/// Copied from [HouseExpenses].
class HouseExpensesProvider extends AutoDisposeAsyncNotifierProviderImpl<
    HouseExpenses, CursorPageState<Expense>> {
  /// Cursor-paginated feed of one house's expense log, newest incurred-date
  /// first, optionally filtered by [category] (server-side). Pull-to-refresh
  /// re-runs [build]; the load-more affordance calls [loadMore].
  ///
  /// Copied from [HouseExpenses].
  HouseExpensesProvider(
    String houseId, {
    ExpenseCategory? category,
  }) : this._internal(
          () => HouseExpenses()
            ..houseId = houseId
            ..category = category,
          from: houseExpensesProvider,
          name: r'houseExpensesProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$houseExpensesHash,
          dependencies: HouseExpensesFamily._dependencies,
          allTransitiveDependencies:
              HouseExpensesFamily._allTransitiveDependencies,
          houseId: houseId,
          category: category,
        );

  HouseExpensesProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.houseId,
    required this.category,
  }) : super.internal();

  final String houseId;
  final ExpenseCategory? category;

  @override
  FutureOr<CursorPageState<Expense>> runNotifierBuild(
    covariant HouseExpenses notifier,
  ) {
    return notifier.build(houseId, category: category);
  }

  @override
  Override overrideWith(HouseExpenses Function() create) {
    return ProviderOverride(
      origin: this,
      override: HouseExpensesProvider._internal(
        () => create()
          ..houseId = houseId
          ..category = category,
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        houseId: houseId,
        category: category,
      ),
    );
  }

  @override
  AutoDisposeAsyncNotifierProviderElement<HouseExpenses,
      CursorPageState<Expense>> createElement() {
    return _HouseExpensesProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is HouseExpensesProvider &&
        other.houseId == houseId &&
        other.category == category;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, houseId.hashCode);
    hash = _SystemHash.combine(hash, category.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin HouseExpensesRef
    on AutoDisposeAsyncNotifierProviderRef<CursorPageState<Expense>> {
  /// The parameter `houseId` of this provider.
  String get houseId;

  /// The parameter `category` of this provider.
  ExpenseCategory? get category;
}

class _HouseExpensesProviderElement
    extends AutoDisposeAsyncNotifierProviderElement<HouseExpenses,
        CursorPageState<Expense>> with HouseExpensesRef {
  _HouseExpensesProviderElement(super.provider);

  @override
  String get houseId => (origin as HouseExpensesProvider).houseId;
  @override
  ExpenseCategory? get category =>
      (origin as HouseExpensesProvider).category;
}

// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
