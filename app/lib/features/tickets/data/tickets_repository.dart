import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_client.dart';
import '../domain/models.dart';

final ticketsRepositoryProvider = Provider<TicketsRepository>(
  (ref) => TicketsRepository(ref.watch(dioProvider)),
);

class TicketsRepository {
  TicketsRepository(this._dio);

  final Dio _dio;

  Future<List<Ticket>> myTickets() async {
    final response = await _dio.get('/tickets/me');
    return _tickets(response);
  }

  Future<List<Ticket>> ownerTickets() async {
    final response = await _dio.get('/tickets');
    return _tickets(response);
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

  static List<Ticket> _tickets(Response<dynamic> response) => [
        for (final ticket in response.data as List)
          Ticket.fromJson(ticket as Map<String, dynamic>),
      ];
}
