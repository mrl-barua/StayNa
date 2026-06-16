import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/subscription_repository.dart';
import '../domain/models.dart';

part 'subscription_providers.g.dart';

/// The owner's current tier, caps, and active usage — feeds the Dashboard.
@riverpod
Future<Subscription> subscription(Ref ref) {
  return ref.watch(subscriptionRepositoryProvider).mine();
}
