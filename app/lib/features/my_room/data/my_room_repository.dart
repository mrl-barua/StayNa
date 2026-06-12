import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/models.dart';

final myRoomRepositoryProvider = Provider<MyRoomRepository>(
  (ref) => MyRoomRepository(ref.watch(dioProvider)),
);

class MyRoomRepository {
  MyRoomRepository(this._dio);

  final Dio _dio;

  /// Null when the account has no active tenancy (e.g. just moved out).
  Future<MyRoom?> myRoom() async {
    try {
      final response = await _dio.get('/tenancies/me');
      return MyRoom.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<List<Vacancy>> vacancies() async {
    final response = await _dio.get('/rooms/vacancies');
    return [
      for (final vacancy in response.data as List)
        Vacancy.fromJson(vacancy as Map<String, dynamic>),
    ];
  }
}
