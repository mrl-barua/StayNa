// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'tickets_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$myTicketsHash() => r'0cc706ffdf2cee28da5ba63286e6f5030b63025b';

/// The logged-in tenant's tickets, newest first.
///
/// Copied from [myTickets].
@ProviderFor(myTickets)
final myTicketsProvider = AutoDisposeFutureProvider<List<Ticket>>.internal(
  myTickets,
  name: r'myTicketsProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$myTicketsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef MyTicketsRef = AutoDisposeFutureProviderRef<List<Ticket>>;
String _$ownerTicketsHash() => r'be80ed38c3452c5423598d3d03d45d5bedcb2ba2';

/// Tickets across the owner's houses, newest first.
///
/// Copied from [ownerTickets].
@ProviderFor(ownerTickets)
final ownerTicketsProvider = AutoDisposeFutureProvider<List<Ticket>>.internal(
  ownerTickets,
  name: r'ownerTicketsProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$ownerTicketsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef OwnerTicketsRef = AutoDisposeFutureProviderRef<List<Ticket>>;
String _$ticketDetailHash() => r'4b7f36a9f7e7e652ce5d8a477338b55bae349c94';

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

/// See also [ticketDetail].
@ProviderFor(ticketDetail)
const ticketDetailProvider = TicketDetailFamily();

/// See also [ticketDetail].
class TicketDetailFamily extends Family<AsyncValue<Ticket>> {
  /// See also [ticketDetail].
  const TicketDetailFamily();

  /// See also [ticketDetail].
  TicketDetailProvider call(
    String ticketId,
  ) {
    return TicketDetailProvider(
      ticketId,
    );
  }

  @override
  TicketDetailProvider getProviderOverride(
    covariant TicketDetailProvider provider,
  ) {
    return call(
      provider.ticketId,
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
  String? get name => r'ticketDetailProvider';
}

/// See also [ticketDetail].
class TicketDetailProvider extends AutoDisposeFutureProvider<Ticket> {
  /// See also [ticketDetail].
  TicketDetailProvider(
    String ticketId,
  ) : this._internal(
          (ref) => ticketDetail(
            ref as TicketDetailRef,
            ticketId,
          ),
          from: ticketDetailProvider,
          name: r'ticketDetailProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$ticketDetailHash,
          dependencies: TicketDetailFamily._dependencies,
          allTransitiveDependencies:
              TicketDetailFamily._allTransitiveDependencies,
          ticketId: ticketId,
        );

  TicketDetailProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.ticketId,
  }) : super.internal();

  final String ticketId;

  @override
  Override overrideWith(
    FutureOr<Ticket> Function(TicketDetailRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: TicketDetailProvider._internal(
        (ref) => create(ref as TicketDetailRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        ticketId: ticketId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<Ticket> createElement() {
    return _TicketDetailProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is TicketDetailProvider && other.ticketId == ticketId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, ticketId.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin TicketDetailRef on AutoDisposeFutureProviderRef<Ticket> {
  /// The parameter `ticketId` of this provider.
  String get ticketId;
}

class _TicketDetailProviderElement
    extends AutoDisposeFutureProviderElement<Ticket> with TicketDetailRef {
  _TicketDetailProviderElement(super.provider);

  @override
  String get ticketId => (origin as TicketDetailProvider).ticketId;
}
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
