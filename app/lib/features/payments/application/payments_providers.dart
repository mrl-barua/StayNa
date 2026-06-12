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
