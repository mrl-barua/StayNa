import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../application/rooms_providers.dart';

class HouseDetailScreen extends ConsumerWidget {
  const HouseDetailScreen({required this.houseId, super.key});

  final String houseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(roomsOverviewProvider);

    return overview.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('House')),
        body: const SkeletonList(rows: 3),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: const Text('House')),
        body: ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(roomsOverviewProvider),
        ),
      ),
      data: (groups) {
        final group = groups.where((g) => g.house.id == houseId).firstOrNull;
        if (group == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('House')),
            body: const Center(child: Text('House not found')),
          );
        }
        final house = group.house;
        return Scaffold(
          appBar: AppBar(title: Text(house.name)),
          body: RefreshIndicator(
            onRefresh: () => ref.refresh(roomsOverviewProvider.future),
            child: ListView(
              children: [
                _OrderingSection(
                  houseId: house.id,
                  enabled: house.orderingEnabled,
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _OrderingSection extends ConsumerStatefulWidget {
  const _OrderingSection({required this.houseId, required this.enabled});

  final String houseId;
  final bool enabled;

  @override
  ConsumerState<_OrderingSection> createState() => _OrderingSectionState();
}

class _OrderingSectionState extends ConsumerState<_OrderingSection> {
  bool _busy = false;

  Future<void> _toggle(bool value) async {
    setState(() => _busy = true);
    try {
      await ref.read(dioProvider).patch(
            '/houses/${widget.houseId}/ordering',
            data: {'enabled': value},
          );
      // Refresh the rooms overview so the toggle reflects server truth.
      ref.invalidate(roomsOverviewProvider);
    } on DioException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(apiErrorMessage(e))),
        // 403 from the server = non-Pro owner; the message will say to upgrade.
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Ordering'),
        SwitchListTile(
          value: widget.enabled,
          onChanged: _busy ? null : _toggle,
          title: const Text('Enable ordering'),
          subtitle: Text(
            widget.enabled
                ? "Tenants can browse this house's catalog and place orders."
                : "Turn on to sell water, food, or load to this house's tenants. (Pro)",
            style: TextStyle(color: colors.textSecondary),
          ),
        ),
        if (widget.enabled) ...[
          ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('Catalog'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                context.push('/o/rooms/house/${widget.houseId}/catalog'),
          ),
          Divider(height: 0.5, indent: 72, color: colors.divider),
          // Orders route is registered in Task 6 (OwnerOrdersScreen).
          ListTile(
            leading: const Icon(Icons.receipt_long_outlined),
            title: const Text('Orders'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                context.push('/o/rooms/house/${widget.houseId}/orders'),
          ),
          Divider(height: 0.5, indent: 72, color: colors.divider),
        ],
      ],
    );
  }
}
