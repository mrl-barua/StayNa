// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rooms_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$roomsOverviewHash() => r'd6ff999f1972812915307e7f0ce41abf730a30e1';

/// All houses with their rooms — the Rooms tab is one grouped list.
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
  RoomDetailProvider call(
    String roomId,
  ) {
    return RoomDetailProvider(
      roomId,
    );
  }

  @override
  RoomDetailProvider getProviderOverride(
    covariant RoomDetailProvider provider,
  ) {
    return call(
      provider.roomId,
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
  String? get name => r'roomDetailProvider';
}

/// See also [roomDetail].
class RoomDetailProvider extends AutoDisposeFutureProvider<RoomDetail> {
  /// See also [roomDetail].
  RoomDetailProvider(
    String roomId,
  ) : this._internal(
          (ref) => roomDetail(
            ref as RoomDetailRef,
            roomId,
          ),
          from: roomDetailProvider,
          name: r'roomDetailProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$roomDetailHash,
          dependencies: RoomDetailFamily._dependencies,
          allTransitiveDependencies:
              RoomDetailFamily._allTransitiveDependencies,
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
    extends AutoDisposeFutureProviderElement<RoomDetail> with RoomDetailRef {
  _RoomDetailProviderElement(super.provider);

  @override
  String get roomId => (origin as RoomDetailProvider).roomId;
}
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
