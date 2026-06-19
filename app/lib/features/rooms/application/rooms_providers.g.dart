// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rooms_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$roomsOverviewHash() => r'35cfb7ff494586bd18523170eac9f4356c40a950';

/// All houses with their rooms — the Rooms tab is one grouped list, fetched in
/// a single round-trip via GET /houses/overview (replaces the prior
/// listHouses() + N× listRooms() fan-out).
///
/// Copied from [roomsOverview].
@ProviderFor(roomsOverview)
final roomsOverviewProvider =
    AutoDisposeFutureProvider<List<HouseWithRooms>>.internal(
      roomsOverview,
      name: r'roomsOverviewProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$roomsOverviewHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef RoomsOverviewRef = AutoDisposeFutureProviderRef<List<HouseWithRooms>>;
String _$roomDetailHash() => r'cc48b9784cfec71960f6514bb5cd158978a3ba9d';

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

/// See also [roomDetail].
@ProviderFor(roomDetail)
const roomDetailProvider = RoomDetailFamily();

/// See also [roomDetail].
class RoomDetailFamily extends Family<AsyncValue<RoomDetail>> {
  /// See also [roomDetail].
  const RoomDetailFamily();

  /// See also [roomDetail].
  RoomDetailProvider call(String roomId) {
    return RoomDetailProvider(roomId);
  }

  @override
  RoomDetailProvider getProviderOverride(
    covariant RoomDetailProvider provider,
  ) {
    return call(provider.roomId);
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'roomDetailProvider';
}

/// See also [roomDetail].
class RoomDetailProvider extends AutoDisposeFutureProvider<RoomDetail> {
  /// See also [roomDetail].
  RoomDetailProvider(String roomId)
    : this._internal(
        (ref) => roomDetail(ref as RoomDetailRef, roomId),
        from: roomDetailProvider,
        name: r'roomDetailProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$roomDetailHash,
        dependencies: RoomDetailFamily._dependencies,
        allTransitiveDependencies: RoomDetailFamily._allTransitiveDependencies,
        roomId: roomId,
      );

  RoomDetailProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.roomId,
  }) : super.internal();

  final String roomId;

  @override
  Override overrideWith(
    FutureOr<RoomDetail> Function(RoomDetailRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: RoomDetailProvider._internal(
        (ref) => create(ref as RoomDetailRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        roomId: roomId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<RoomDetail> createElement() {
    return _RoomDetailProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is RoomDetailProvider && other.roomId == roomId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, roomId.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin RoomDetailRef on AutoDisposeFutureProviderRef<RoomDetail> {
  /// The parameter `roomId` of this provider.
  String get roomId;
}

class _RoomDetailProviderElement
    extends AutoDisposeFutureProviderElement<RoomDetail>
    with RoomDetailRef {
  _RoomDetailProviderElement(super.provider);

  @override
  String get roomId => (origin as RoomDetailProvider).roomId;
}

String _$tenancyDetailHash() => r'3957c0c16abbf23bd7c6c25fea4824b314ed1c22';

/// Full tenancy detail (contact, owner-managed address/ID, active invite).
///
/// Copied from [tenancyDetail].
@ProviderFor(tenancyDetail)
const tenancyDetailProvider = TenancyDetailFamily();

/// Full tenancy detail (contact, owner-managed address/ID, active invite).
///
/// Copied from [tenancyDetail].
class TenancyDetailFamily extends Family<AsyncValue<TenancyDetail>> {
  /// Full tenancy detail (contact, owner-managed address/ID, active invite).
  ///
  /// Copied from [tenancyDetail].
  const TenancyDetailFamily();

  /// Full tenancy detail (contact, owner-managed address/ID, active invite).
  ///
  /// Copied from [tenancyDetail].
  TenancyDetailProvider call(String tenancyId) {
    return TenancyDetailProvider(tenancyId);
  }

  @override
  TenancyDetailProvider getProviderOverride(
    covariant TenancyDetailProvider provider,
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
  String? get name => r'tenancyDetailProvider';
}

/// Full tenancy detail (contact, owner-managed address/ID, active invite).
///
/// Copied from [tenancyDetail].
class TenancyDetailProvider extends AutoDisposeFutureProvider<TenancyDetail> {
  /// Full tenancy detail (contact, owner-managed address/ID, active invite).
  ///
  /// Copied from [tenancyDetail].
  TenancyDetailProvider(String tenancyId)
    : this._internal(
        (ref) => tenancyDetail(ref as TenancyDetailRef, tenancyId),
        from: tenancyDetailProvider,
        name: r'tenancyDetailProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$tenancyDetailHash,
        dependencies: TenancyDetailFamily._dependencies,
        allTransitiveDependencies:
            TenancyDetailFamily._allTransitiveDependencies,
        tenancyId: tenancyId,
      );

  TenancyDetailProvider._internal(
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
    FutureOr<TenancyDetail> Function(TenancyDetailRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: TenancyDetailProvider._internal(
        (ref) => create(ref as TenancyDetailRef),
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
  AutoDisposeFutureProviderElement<TenancyDetail> createElement() {
    return _TenancyDetailProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is TenancyDetailProvider && other.tenancyId == tenancyId;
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
mixin TenancyDetailRef on AutoDisposeFutureProviderRef<TenancyDetail> {
  /// The parameter `tenancyId` of this provider.
  String get tenancyId;
}

class _TenancyDetailProviderElement
    extends AutoDisposeFutureProviderElement<TenancyDetail>
    with TenancyDetailRef {
  _TenancyDetailProviderElement(super.provider);

  @override
  String get tenancyId => (origin as TenancyDetailProvider).tenancyId;
}

String _$tenancyGuestsHash() => r'1fbd94223974ddc861efef368d747f5929b016c1';

/// Active guests on a tenancy (owner view).
///
/// Copied from [tenancyGuests].
@ProviderFor(tenancyGuests)
const tenancyGuestsProvider = TenancyGuestsFamily();

/// Active guests on a tenancy (owner view).
///
/// Copied from [tenancyGuests].
class TenancyGuestsFamily extends Family<AsyncValue<List<Guest>>> {
  /// Active guests on a tenancy (owner view).
  ///
  /// Copied from [tenancyGuests].
  const TenancyGuestsFamily();

  /// Active guests on a tenancy (owner view).
  ///
  /// Copied from [tenancyGuests].
  TenancyGuestsProvider call(String tenancyId) {
    return TenancyGuestsProvider(tenancyId);
  }

  @override
  TenancyGuestsProvider getProviderOverride(
    covariant TenancyGuestsProvider provider,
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
  String? get name => r'tenancyGuestsProvider';
}

/// Active guests on a tenancy (owner view).
///
/// Copied from [tenancyGuests].
class TenancyGuestsProvider extends AutoDisposeFutureProvider<List<Guest>> {
  /// Active guests on a tenancy (owner view).
  ///
  /// Copied from [tenancyGuests].
  TenancyGuestsProvider(String tenancyId)
    : this._internal(
        (ref) => tenancyGuests(ref as TenancyGuestsRef, tenancyId),
        from: tenancyGuestsProvider,
        name: r'tenancyGuestsProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$tenancyGuestsHash,
        dependencies: TenancyGuestsFamily._dependencies,
        allTransitiveDependencies:
            TenancyGuestsFamily._allTransitiveDependencies,
        tenancyId: tenancyId,
      );

  TenancyGuestsProvider._internal(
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
    FutureOr<List<Guest>> Function(TenancyGuestsRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: TenancyGuestsProvider._internal(
        (ref) => create(ref as TenancyGuestsRef),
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
  AutoDisposeFutureProviderElement<List<Guest>> createElement() {
    return _TenancyGuestsProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is TenancyGuestsProvider && other.tenancyId == tenancyId;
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
mixin TenancyGuestsRef on AutoDisposeFutureProviderRef<List<Guest>> {
  /// The parameter `tenancyId` of this provider.
  String get tenancyId;
}

class _TenancyGuestsProviderElement
    extends AutoDisposeFutureProviderElement<List<Guest>>
    with TenancyGuestsRef {
  _TenancyGuestsProviderElement(super.provider);

  @override
  String get tenancyId => (origin as TenancyGuestsProvider).tenancyId;
}

// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
