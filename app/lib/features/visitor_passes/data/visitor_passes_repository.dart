import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/utils/cursor_page.dart';
import '../domain/models.dart';

final visitorPassesRepositoryProvider = Provider<VisitorPassesRepository>(
  (ref) => VisitorPassesRepository(ref.watch(dioProvider)),
);

class VisitorPassesRepository {
  VisitorPassesRepository(this._dio);

  final Dio _dio;

  /// One cursor-paginated page of the tenant's visitor passes (newest first).
  /// Pass [cursor] (the previous page's `nextCursor`) for the next page;
  /// [limit] is clamped server-side to 1..100 (default 20).
  Future<CursorPage<VisitorPass>> myPasses({String? cursor, int? limit}) async {
    final response = await _dio.get('/visitor-passes/me', queryParameters: {
      if (cursor != null) 'cursor': cursor,
      if (limit != null) 'limit': limit,
    });
    return _passPage(response);
  }

  /// One cursor-paginated page of passes across the owner's houses,
  /// newest first.
  Future<CursorPage<VisitorPass>> ownerPasses({
    String? cursor,
    int? limit,
  }) async {
    final response = await _dio.get('/visitor-passes/owner', queryParameters: {
      if (cursor != null) 'cursor': cursor,
      if (limit != null) 'limit': limit,
    });
    return _passPage(response);
  }

  Future<void> create({
    required String visitorName,
    required DateTime visitDate,
    required int durationDays,
    String? note,
  }) async {
    await _dio.post('/visitor-passes', data: {
      'visitorName': visitorName,
      // Plain YYYY-MM-DD (the bills dueDate treatment) — the backend rejects
      // datetimes so the Manila calendar date can't shift in storage.
      'visitDate': visitDate.toIso8601String().split('T').first,
      'durationDays': durationDays,
      if (note != null && note.isNotEmpty) 'note': note,
    });
  }

  Future<void> cancel(String passId) async {
    await _dio.post('/visitor-passes/$passId/cancel');
  }

  Future<void> approve(String passId) async {
    await _dio.post('/visitor-passes/$passId/approve');
  }

  Future<void> deny(String passId, {String? note}) async {
    await _dio.post('/visitor-passes/$passId/deny', data: {
      if (note != null && note.isNotEmpty) 'decisionNote': note,
    });
  }

  static CursorPage<VisitorPass> _passPage(Response<dynamic> response) =>
      CursorPage.fromJson(
        response.data as Map<String, dynamic>,
        VisitorPass.fromJson,
      );
}
