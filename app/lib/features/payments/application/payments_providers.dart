import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../bills/domain/models.dart';
import '../data/payments_repository.dart';
import '../domain/models.dart';

part 'payments_providers.g.dart';

/// Payment submissions across the owner's houses, newest first.
@riverpod
Future<List<PaymentReview>> ownerPayments(Ref ref, {PaymentStatus? status}) {
  return ref.watch(paymentsRepositoryProvider).list(status: status);
}

/// A single payment for the review screen when only its id is known (a cold
/// notification/deep-link tap). Resolves null if it is no longer in the queue.
@riverpod
Future<PaymentReview?> paymentById(Ref ref, String paymentId) {
  return ref.watch(paymentsRepositoryProvider).findById(paymentId);
}
