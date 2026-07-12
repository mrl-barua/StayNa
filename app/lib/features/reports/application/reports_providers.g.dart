// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reports_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$arrearsReportHash() => r'16254458839d6304ef74971f536ee645f6e7af61';

/// See also [arrearsReport].
@ProviderFor(arrearsReport)
final arrearsReportProvider = AutoDisposeFutureProvider<ArrearsReport>.internal(
  arrearsReport,
  name: r'arrearsReportProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$arrearsReportHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef ArrearsReportRef = AutoDisposeFutureProviderRef<ArrearsReport>;
String _$emailSubscriptionHash() =>
    r'2a6c9f0d3e7b4158a2c9d4f7b3e0a15d8c2f6b9a';

/// Whether this owner is opted into the monthly emailed report exports
/// (revenue + arrears XLSX, sent on the 1st of each month).
///
/// Copied from [emailSubscription].
@ProviderFor(emailSubscription)
final emailSubscriptionProvider =
    AutoDisposeFutureProvider<EmailSubscriptionState>.internal(
  emailSubscription,
  name: r'emailSubscriptionProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$emailSubscriptionHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef EmailSubscriptionRef
    = AutoDisposeFutureProviderRef<EmailSubscriptionState>;
String _$revenueReportHash() => r'8f3a1c6d2b9e4057a1c8d3f6b2e9a04d7c1f5b8e';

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

/// A Pro owner's revenue + occupancy trend for [fromDate]/[toDate] (YYYY-MM-DD,
/// null for the backend's trailing-12-month default), optionally scoped to
/// one [houseId] (drops the per-house breakdown — see RevenueReport.houses).
///
/// Copied from [revenueReport].
@ProviderFor(revenueReport)
const revenueReportProvider = RevenueReportFamily();

/// A Pro owner's revenue + occupancy trend for [fromDate]/[toDate] (YYYY-MM-DD,
/// null for the backend's trailing-12-month default), optionally scoped to
/// one [houseId] (drops the per-house breakdown — see RevenueReport.houses).
///
/// Copied from [revenueReport].
class RevenueReportFamily extends Family<AsyncValue<RevenueReport>> {
  /// A Pro owner's revenue + occupancy trend for [fromDate]/[toDate] (YYYY-MM-DD,
  /// null for the backend's trailing-12-month default), optionally scoped to
  /// one [houseId] (drops the per-house breakdown — see RevenueReport.houses).
  ///
  /// Copied from [revenueReport].
  const RevenueReportFamily();

  /// A Pro owner's revenue + occupancy trend for [fromDate]/[toDate] (YYYY-MM-DD,
  /// null for the backend's trailing-12-month default), optionally scoped to
  /// one [houseId] (drops the per-house breakdown — see RevenueReport.houses).
  ///
  /// Copied from [revenueReport].
  RevenueReportProvider call({
    String? fromDate,
    String? toDate,
    String? houseId,
  }) {
    return RevenueReportProvider(
      fromDate: fromDate,
      toDate: toDate,
      houseId: houseId,
    );
  }

  @override
  RevenueReportProvider getProviderOverride(
    covariant RevenueReportProvider provider,
  ) {
    return call(
      fromDate: provider.fromDate,
      toDate: provider.toDate,
      houseId: provider.houseId,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'revenueReportProvider';
}

/// A Pro owner's revenue + occupancy trend for [fromDate]/[toDate] (YYYY-MM-DD,
/// null for the backend's trailing-12-month default), optionally scoped to
/// one [houseId] (drops the per-house breakdown — see RevenueReport.houses).
///
/// Copied from [revenueReport].
class RevenueReportProvider extends AutoDisposeFutureProvider<RevenueReport> {
  /// A Pro owner's revenue + occupancy trend for [fromDate]/[toDate] (YYYY-MM-DD,
  /// null for the backend's trailing-12-month default), optionally scoped to
  /// one [houseId] (drops the per-house breakdown — see RevenueReport.houses).
  ///
  /// Copied from [revenueReport].
  RevenueReportProvider({String? fromDate, String? toDate, String? houseId})
    : this._internal(
        (ref) => revenueReport(
          ref as RevenueReportRef,
          fromDate: fromDate,
          toDate: toDate,
          houseId: houseId,
        ),
        from: revenueReportProvider,
        name: r'revenueReportProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$revenueReportHash,
        dependencies: RevenueReportFamily._dependencies,
        allTransitiveDependencies:
            RevenueReportFamily._allTransitiveDependencies,
        fromDate: fromDate,
        toDate: toDate,
        houseId: houseId,
      );

  RevenueReportProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.fromDate,
    required this.toDate,
    required this.houseId,
  }) : super.internal();

  final String? fromDate;
  final String? toDate;
  final String? houseId;

  @override
  Override overrideWith(
    FutureOr<RevenueReport> Function(RevenueReportRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: RevenueReportProvider._internal(
        (ref) => create(ref as RevenueReportRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        fromDate: fromDate,
        toDate: toDate,
        houseId: houseId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<RevenueReport> createElement() {
    return _RevenueReportProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is RevenueReportProvider &&
        other.fromDate == fromDate &&
        other.toDate == toDate &&
        other.houseId == houseId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, fromDate.hashCode);
    hash = _SystemHash.combine(hash, toDate.hashCode);
    hash = _SystemHash.combine(hash, houseId.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin RevenueReportRef on AutoDisposeFutureProviderRef<RevenueReport> {
  /// The parameter `fromDate` of this provider.
  String? get fromDate;

  /// The parameter `toDate` of this provider.
  String? get toDate;

  /// The parameter `houseId` of this provider.
  String? get houseId;
}

class _RevenueReportProviderElement
    extends AutoDisposeFutureProviderElement<RevenueReport>
    with RevenueReportRef {
  _RevenueReportProviderElement(super.provider);

  @override
  String? get fromDate => (origin as RevenueReportProvider).fromDate;
  @override
  String? get toDate => (origin as RevenueReportProvider).toDate;
  @override
  String? get houseId => (origin as RevenueReportProvider).houseId;
}

String _$pnlReportHash() => r'3d8e1a4f2c9b6057d1a8c3f6b2e9a04d7c1f5b8f';

/// A Pro owner's P&L (revenue - expenses = net) trend for [fromDate]/[toDate]
/// (YYYY-MM-DD, null for the backend's trailing-12-month default), optionally
/// scoped to one [houseId] (drops the per-house breakdown — see PnlReport.houses).
///
/// Copied from [pnlReport].
@ProviderFor(pnlReport)
const pnlReportProvider = PnlReportFamily();

/// A Pro owner's P&L (revenue - expenses = net) trend for [fromDate]/[toDate]
/// (YYYY-MM-DD, null for the backend's trailing-12-month default), optionally
/// scoped to one [houseId] (drops the per-house breakdown — see PnlReport.houses).
///
/// Copied from [pnlReport].
class PnlReportFamily extends Family<AsyncValue<PnlReport>> {
  /// A Pro owner's P&L (revenue - expenses = net) trend for [fromDate]/[toDate]
  /// (YYYY-MM-DD, null for the backend's trailing-12-month default), optionally
  /// scoped to one [houseId] (drops the per-house breakdown — see PnlReport.houses).
  ///
  /// Copied from [pnlReport].
  const PnlReportFamily();

  /// A Pro owner's P&L (revenue - expenses = net) trend for [fromDate]/[toDate]
  /// (YYYY-MM-DD, null for the backend's trailing-12-month default), optionally
  /// scoped to one [houseId] (drops the per-house breakdown — see PnlReport.houses).
  ///
  /// Copied from [pnlReport].
  PnlReportProvider call({
    String? fromDate,
    String? toDate,
    String? houseId,
  }) {
    return PnlReportProvider(
      fromDate: fromDate,
      toDate: toDate,
      houseId: houseId,
    );
  }

  @override
  PnlReportProvider getProviderOverride(
    covariant PnlReportProvider provider,
  ) {
    return call(
      fromDate: provider.fromDate,
      toDate: provider.toDate,
      houseId: provider.houseId,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'pnlReportProvider';
}

/// A Pro owner's P&L (revenue - expenses = net) trend for [fromDate]/[toDate]
/// (YYYY-MM-DD, null for the backend's trailing-12-month default), optionally
/// scoped to one [houseId] (drops the per-house breakdown — see PnlReport.houses).
///
/// Copied from [pnlReport].
class PnlReportProvider extends AutoDisposeFutureProvider<PnlReport> {
  /// A Pro owner's P&L (revenue - expenses = net) trend for [fromDate]/[toDate]
  /// (YYYY-MM-DD, null for the backend's trailing-12-month default), optionally
  /// scoped to one [houseId] (drops the per-house breakdown — see PnlReport.houses).
  ///
  /// Copied from [pnlReport].
  PnlReportProvider({String? fromDate, String? toDate, String? houseId})
    : this._internal(
        (ref) => pnlReport(
          ref as PnlReportRef,
          fromDate: fromDate,
          toDate: toDate,
          houseId: houseId,
        ),
        from: pnlReportProvider,
        name: r'pnlReportProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$pnlReportHash,
        dependencies: PnlReportFamily._dependencies,
        allTransitiveDependencies:
            PnlReportFamily._allTransitiveDependencies,
        fromDate: fromDate,
        toDate: toDate,
        houseId: houseId,
      );

  PnlReportProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.fromDate,
    required this.toDate,
    required this.houseId,
  }) : super.internal();

  final String? fromDate;
  final String? toDate;
  final String? houseId;

  @override
  Override overrideWith(
    FutureOr<PnlReport> Function(PnlReportRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: PnlReportProvider._internal(
        (ref) => create(ref as PnlReportRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        fromDate: fromDate,
        toDate: toDate,
        houseId: houseId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<PnlReport> createElement() {
    return _PnlReportProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is PnlReportProvider &&
        other.fromDate == fromDate &&
        other.toDate == toDate &&
        other.houseId == houseId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, fromDate.hashCode);
    hash = _SystemHash.combine(hash, toDate.hashCode);
    hash = _SystemHash.combine(hash, houseId.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin PnlReportRef on AutoDisposeFutureProviderRef<PnlReport> {
  /// The parameter `fromDate` of this provider.
  String? get fromDate;

  /// The parameter `toDate` of this provider.
  String? get toDate;

  /// The parameter `houseId` of this provider.
  String? get houseId;
}

class _PnlReportProviderElement
    extends AutoDisposeFutureProviderElement<PnlReport>
    with PnlReportRef {
  _PnlReportProviderElement(super.provider);

  @override
  String? get fromDate => (origin as PnlReportProvider).fromDate;
  @override
  String? get toDate => (origin as PnlReportProvider).toDate;
  @override
  String? get houseId => (origin as PnlReportProvider).houseId;
}

// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
