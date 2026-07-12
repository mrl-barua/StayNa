import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/ordering_repository.dart';
import '../domain/models.dart';

part 'ordering_providers.g.dart';

@riverpod
Future<List<CatalogItem>> ownerCatalog(Ref ref, String houseId) {
  return ref.watch(orderingRepositoryProvider).ownerCatalog(houseId);
}

@riverpod
Future<List<Order>> ownerOrders(Ref ref, String houseId) {
  return ref.watch(orderingRepositoryProvider).ownerOrders(houseId);
}

@riverpod
Future<List<CatalogItem>> tenantCatalog(Ref ref, String tenancyId) {
  return ref.watch(orderingRepositoryProvider).tenantCatalog(tenancyId);
}

@riverpod
Future<List<Order>> tenantOrders(Ref ref, String tenancyId) {
  return ref.watch(orderingRepositoryProvider).tenantOrders(tenancyId);
}

/// Immutable cart state for one tenancy. The order note is NOT part of this
/// state — the cart sheet keeps it in a local controller and passes it
/// straight to `placeOrder`.
class CartState {
  const CartState({this.items = const {}});
  final Map<CatalogItem, int> items; // item -> quantity

  double get total =>
      items.entries.fold(0, (sum, e) => sum + e.key.effectivePrice * e.value);
  int get count => items.values.fold(0, (sum, q) => sum + q);
  bool get isEmpty => items.isEmpty;

  List<({String catalogItemId, int quantity})> get lines => [
        for (final e in items.entries)
          (catalogItemId: e.key.id, quantity: e.value),
      ];

  CartState copyWith({Map<CatalogItem, int>? items}) =>
      CartState(items: items ?? this.items);
}

@riverpod
class OrderCart extends _$OrderCart {
  @override
  CartState build(String tenancyId) => const CartState();

  void add(CatalogItem item) {
    final next = Map<CatalogItem, int>.from(state.items);
    next[item] = (next[item] ?? 0) + 1;
    state = state.copyWith(items: next);
  }

  void decrement(CatalogItem item) {
    final next = Map<CatalogItem, int>.from(state.items);
    final q = (next[item] ?? 0) - 1;
    if (q <= 0) {
      next.remove(item);
    } else {
      next[item] = q;
    }
    state = state.copyWith(items: next);
  }

  void clear() => state = const CartState();
}
