import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/notifications_repository.dart';
import '../domain/models.dart';

part 'notifications_providers.g.dart';

/// The logged-in user's notifications, newest first.
@riverpod
Future<List<AppNotification>> notifications(Ref ref) {
  return ref.watch(notificationsRepositoryProvider).list();
}

/// Unread count feeding the nav-tab badge (tenant) and bell (owner).
@riverpod
Future<int> unreadCount(Ref ref) {
  return ref.watch(notificationsRepositoryProvider).unreadCount();
}
