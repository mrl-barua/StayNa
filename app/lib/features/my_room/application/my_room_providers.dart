import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/my_room_repository.dart';
import '../domain/models.dart';

part 'my_room_providers.g.dart';

@riverpod
Future<MyRoom?> myRoom(Ref ref) {
  return ref.watch(myRoomRepositoryProvider).myRoom();
}

@riverpod
Future<List<Vacancy>> vacancies(Ref ref) {
  return ref.watch(myRoomRepositoryProvider).vacancies();
}
