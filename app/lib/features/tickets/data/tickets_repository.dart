import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_client.dart';
import '../../../core/utils/cursor_page.dart';
import '../domain/models.dart';

final ticketsRepositoryProvider = Provider<TicketsRepository>(
  (ref) => TicketsRepository(ref.watch(dioProvider)),
);

class TicketsRepository {
  TicketsRepository(this._dio);

  final Dio _dio;

  /// One cursor-paginated page of the tenant's tickets (newest first). Pass
  /// [cursor] (the previous page's `nextCursor`) for the next page; [limit]
  /// is clamped server-side to 1..100 (default 20).
  Future<CursorPage<Ticket>> myTickets({String? cursor, int? limit}) async {
    final response = await _dio.get('/tickets/me', queryParameters: {
      if (cursor != null) 'cursor': cursor,
      if (limit != null) 'limit': limit,
    });
    return _ticketPage(response);
  }

  /// One cursor-paginated page of tickets across the owner's houses,
  /// newest first.
  Future<CursorPage<Ticket>> ownerTickets({String? cursor, int? limit}) async {
    final response = await _dio.get('/tickets', queryParameters: {
      if (cursor != null) 'cursor': cursor,
      if (limit != null) 'limit': limit,
    });
    return _ticketPage(response);
  }

  Future<Ticket> detail(String ticketId) async {
    final response = await _dio.get('/tickets/$ticketId');
    return Ticket.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> create({
    required TicketCategory category,
    required String title,
    required String description,
    required List<XFile> photos,
  }) async {
    final form = FormData.fromMap({
      'category': category.api,
      'title': title,
      'description': description,
    });
    for (final photo in photos) {
      form.files.add(MapEntry(
        'photos',
        await MultipartFile.fromFile(photo.path, filename: photo.name),
      ));
    }
    await _dio.post('/tickets', data: form);
  }

  Future<void> updateStatus(String ticketId, TicketStatus status) async {
    await _dio.post('/tickets/$ticketId/status', data: {'status': status.api});
  }

  Future<void> addComment(String ticketId, String body) async {
    await _dio.post('/tickets/$ticketId/comments', data: {'body': body});
  }

  static CursorPage<Ticket> _ticketPage(Response<dynamic> response) =>
      CursorPage.fromJson(
        response.data as Map<String, dynamic>,
        Ticket.fromJson,
      );
}
