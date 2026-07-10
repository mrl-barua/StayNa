// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notifications_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$notificationsHash() => r'7d3e2f1a0b9c8d7e6f5a4b3c2d1e0f9a8b7c6d5e';

/// Cursor-paginated feed of the logged-in user's notifications, newest first
/// (the payment-history pattern). Pull-to-refresh re-runs [build]; the
/// load-more affordance calls [loadMore].
///
/// Copied from [Notifications].
@ProviderFor(Notifications)
final notificationsProvider =
    AutoDisposeAsyncNotifierProvider<
      Notifications,
      CursorPageState<AppNotification>
    >.internal(
      Notifications.new,
      name: r'notificationsProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$notificationsHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

typedef _$Notifications =
    AutoDisposeAsyncNotifier<CursorPageState<AppNotification>>;
String _$unreadCountHash() => r'53604fd66c8cc2e459a9c846a6f2c0954b9a0f6c';

/// Unread count feeding the nav-tab badge (tenant) and bell (owner).
///
/// Copied from [unreadCount].
@ProviderFor(unreadCount)
final unreadCountProvider = AutoDisposeFutureProvider<int>.internal(
  unreadCount,
  name: r'unreadCountProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$unreadCountHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef UnreadCountRef = AutoDisposeFutureProviderRef<int>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
