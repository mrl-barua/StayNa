import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/utils/cursor_page.dart';
import '../domain/models.dart';

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => NotificationsRepository(ref.watch(dioProvider)),
);

class NotificationsRepository {
  NotificationsRepository(this._dio);

  final Dio _dio;

  /// One cursor-paginated page of the user's notifications (newest first).
  /// Pass [cursor] (the previous page's `nextCursor`) for the next page;
  /// [limit] is clamped server-side to 1..100 (default 20).
  Future<CursorPage<AppNotification>> list({
    String? cursor,
    int? limit,
  }) async {
    final response = await _dio.get('/notifications/me', queryParameters: {
      if (cursor != null) 'cursor': cursor,
      if (limit != null) 'limit': limit,
    });
    return CursorPage.fromJson(
      response.data as Map<String, dynamic>,
      AppNotification.fromJson,
    );
  }

  Future<int> unreadCount() async {
    final response = await _dio.get('/notifications/unread-count');
    return (response.data as Map<String, dynamic>)['count'] as int;
  }

  Future<void> markRead(String id) async {
    await _dio.post('/notifications/$id/read');
  }

  Future<void> markAllRead() async {
    await _dio.post('/notifications/read-all');
  }

  Future<void> dismiss(String id) async {
    await _dio.delete('/notifications/$id');
  }
}
