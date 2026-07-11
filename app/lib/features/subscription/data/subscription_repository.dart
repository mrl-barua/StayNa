import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/models.dart';

final subscriptionRepositoryProvider = Provider<SubscriptionRepository>(
  (ref) => SubscriptionRepository(ref.watch(dioProvider)),
);

class SubscriptionRepository {
  SubscriptionRepository(this._dio);

  final Dio _dio;

  Future<Subscription> mine() async {
    final response = await _dio.get('/subscription');
    return Subscription.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> requestUpgrade({
    required Tier requestedTier,
    String? note,
  }) {
    return _dio.post('/subscription/upgrade-request', data: {
      'requestedTier': requestedTier.api,
      if (note != null && note.isNotEmpty) 'note': note,
    });
  }

  Future<void> requestDowngrade({
    required Tier requestedTier,
    String? note,
  }) {
    return _dio.post('/subscription/downgrade-request', data: {
      'requestedTier': requestedTier.api,
      if (note != null && note.isNotEmpty) 'note': note,
    });
  }

  Future<Subscription> cancelSubscription() => _toggle('/subscription/cancel');

  Future<Subscription> resumeSubscription() => _toggle('/subscription/resume');

  Future<Subscription> lockHouse(String houseId) =>
      _toggle('/subscription/houses/$houseId/lock');

  Future<Subscription> unlockHouse(String houseId) =>
      _toggle('/subscription/houses/$houseId/unlock');

  Future<Subscription> lockRoom(String roomId) =>
      _toggle('/subscription/rooms/$roomId/lock');

  Future<Subscription> unlockRoom(String roomId) =>
      _toggle('/subscription/rooms/$roomId/unlock');

  Future<Subscription> _toggle(String path) async {
    final response = await _dio.post(path);
    return Subscription.fromJson(response.data as Map<String, dynamic>);
  }
}
