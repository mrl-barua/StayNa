// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'visitor_passes_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$myVisitorPassesHash() =>
    r'5c1d9e2f3a4b56789012c3d4e5f6a7b8c9d0e1f2';

/// Cursor-paginated feed of the logged-in tenant's visitor passes, newest
/// first (the payment-history pattern). Pull-to-refresh re-runs [build]; the
/// load-more affordance calls [loadMore].
///
/// Copied from [MyVisitorPasses].
@ProviderFor(MyVisitorPasses)
final myVisitorPassesProvider =
    AutoDisposeAsyncNotifierProvider<
      MyVisitorPasses,
      CursorPageState<VisitorPass>
    >.internal(
      MyVisitorPasses.new,
      name: r'myVisitorPassesProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$myVisitorPassesHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

typedef _$MyVisitorPasses = AutoDisposeAsyncNotifier<CursorPageState<VisitorPass>>;
String _$ownerVisitorPassesHash() =>
    r'8b7a6c5d4e3f2a1b0c9d8e7f6a5b4c3d2e1f0a9b';

/// Cursor-paginated feed of visitor passes across the owner's houses,
/// newest first.
///
/// Copied from [OwnerVisitorPasses].
@ProviderFor(OwnerVisitorPasses)
final ownerVisitorPassesProvider =
    AutoDisposeAsyncNotifierProvider<
      OwnerVisitorPasses,
      CursorPageState<VisitorPass>
    >.internal(
      OwnerVisitorPasses.new,
      name: r'ownerVisitorPassesProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$ownerVisitorPassesHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

typedef _$OwnerVisitorPasses =
    AutoDisposeAsyncNotifier<CursorPageState<VisitorPass>>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
