import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/tickets_repository.dart';
import '../domain/models.dart';

part 'tickets_providers.g.dart';

/// The logged-in tenant's tickets, newest first.
@riverpod
Future<List<Ticket>> myTickets(Ref ref) {
  return ref.watch(ticketsRepositoryProvider).myTickets();
}

/// Tickets across the owner's houses, newest first.
@riverpod
Future<List<Ticket>> ownerTickets(Ref ref) {
  return ref.watch(ticketsRepositoryProvider).ownerTickets();
}

@riverpod
Future<Ticket> ticketDetail(Ref ref, String ticketId) {
  return ref.watch(ticketsRepositoryProvider).detail(ticketId);
}
