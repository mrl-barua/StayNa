// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'payments_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$ownerPaymentsHash() => r'b3f690a703ef29b90efd3d0b2f494e9dc2be7dc7';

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

/// Payment submissions across the owner's houses, newest first.
///
/// Copied from [ownerPayments].
@ProviderFor(ownerPayments)
const ownerPaymentsProvider = OwnerPaymentsFamily();

/// Payment submissions across the owner's houses, newest first.
///
/// Copied from [ownerPayments].
class OwnerPaymentsFamily extends Family<AsyncValue<List<PaymentReview>>> {
  /// Payment submissions across the owner's houses, newest first.
  ///
  /// Copied from [ownerPayments].
  const OwnerPaymentsFamily();

  /// Payment submissions across the owner's houses, newest first.
  ///
  /// Copied from [ownerPayments].
  OwnerPaymentsProvider call({PaymentStatus? status}) {
    return OwnerPaymentsProvider(status: status);
  }

  @override
  OwnerPaymentsProvider getProviderOverride(
    covariant OwnerPaymentsProvider provider,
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
  String? get name => r'ownerPaymentsProvider';
}

/// Payment submissions across the owner's houses, newest first.
///
/// Copied from [ownerPayments].
class OwnerPaymentsProvider
    extends AutoDisposeFutureProvider<List<PaymentReview>> {
  /// Payment submissions across the owner's houses, newest first.
  ///
  /// Copied from [ownerPayments].
  OwnerPaymentsProvider({PaymentStatus? status})
    : this._internal(
        (ref) => ownerPayments(ref as OwnerPaymentsRef, status: status),
        from: ownerPaymentsProvider,
        name: r'ownerPaymentsProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$ownerPaymentsHash,
        dependencies: OwnerPaymentsFamily._dependencies,
        allTransitiveDependencies:
            OwnerPaymentsFamily._allTransitiveDependencies,
        status: status,
      );

  OwnerPaymentsProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.status,
  }) : super.internal();

  final PaymentStatus? status;

  @override
  Override overrideWith(
    FutureOr<List<PaymentReview>> Function(OwnerPaymentsRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: OwnerPaymentsProvider._internal(
        (ref) => create(ref as OwnerPaymentsRef),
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
  AutoDisposeFutureProviderElement<List<PaymentReview>> createElement() {
    return _OwnerPaymentsProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is OwnerPaymentsProvider && other.status == status;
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
mixin OwnerPaymentsRef on AutoDisposeFutureProviderRef<List<PaymentReview>> {
  /// The parameter `status` of this provider.
  PaymentStatus? get status;
}

class _OwnerPaymentsProviderElement
    extends AutoDisposeFutureProviderElement<List<PaymentReview>>
    with OwnerPaymentsRef {
  _OwnerPaymentsProviderElement(super.provider);

  @override
  PaymentStatus? get status => (origin as OwnerPaymentsProvider).status;
}

String _$paymentByIdHash() => r'803122066a1832b5d7d978d5f9e1ab75083795ac';

/// A single payment for the review screen when only its id is known (a cold
/// notification/deep-link tap). Resolves null if it is no longer in the queue.
///
/// Copied from [paymentById].
@ProviderFor(paymentById)
const paymentByIdProvider = PaymentByIdFamily();

/// A single payment for the review screen when only its id is known (a cold
/// notification/deep-link tap). Resolves null if it is no longer in the queue.
///
/// Copied from [paymentById].
class PaymentByIdFamily extends Family<AsyncValue<PaymentReview?>> {
  /// A single payment for the review screen when only its id is known (a cold
  /// notification/deep-link tap). Resolves null if it is no longer in the queue.
  ///
  /// Copied from [paymentById].
  const PaymentByIdFamily();

  /// A single payment for the review screen when only its id is known (a cold
  /// notification/deep-link tap). Resolves null if it is no longer in the queue.
  ///
  /// Copied from [paymentById].
  PaymentByIdProvider call(String paymentId) {
    return PaymentByIdProvider(paymentId);
  }

  @override
  PaymentByIdProvider getProviderOverride(
    covariant PaymentByIdProvider provider,
  ) {
    return call(provider.paymentId);
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'paymentByIdProvider';
}

/// A single payment for the review screen when only its id is known (a cold
/// notification/deep-link tap). Resolves null if it is no longer in the queue.
///
/// Copied from [paymentById].
class PaymentByIdProvider extends AutoDisposeFutureProvider<PaymentReview?> {
  /// A single payment for the review screen when only its id is known (a cold
  /// notification/deep-link tap). Resolves null if it is no longer in the queue.
  ///
  /// Copied from [paymentById].
  PaymentByIdProvider(String paymentId)
    : this._internal(
        (ref) => paymentById(ref as PaymentByIdRef, paymentId),
        from: paymentByIdProvider,
        name: r'paymentByIdProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$paymentByIdHash,
        dependencies: PaymentByIdFamily._dependencies,
        allTransitiveDependencies: PaymentByIdFamily._allTransitiveDependencies,
        paymentId: paymentId,
      );

  PaymentByIdProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.paymentId,
  }) : super.internal();

  final String paymentId;

  @override
  Override overrideWith(
    FutureOr<PaymentReview?> Function(PaymentByIdRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: PaymentByIdProvider._internal(
        (ref) => create(ref as PaymentByIdRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        paymentId: paymentId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<PaymentReview?> createElement() {
    return _PaymentByIdProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is PaymentByIdProvider && other.paymentId == paymentId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, paymentId.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin PaymentByIdRef on AutoDisposeFutureProviderRef<PaymentReview?> {
  /// The parameter `paymentId` of this provider.
  String get paymentId;
}

class _PaymentByIdProviderElement
    extends AutoDisposeFutureProviderElement<PaymentReview?>
    with PaymentByIdRef {
  _PaymentByIdProviderElement(super.provider);

  @override
  String get paymentId => (origin as PaymentByIdProvider).paymentId;
}

// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
