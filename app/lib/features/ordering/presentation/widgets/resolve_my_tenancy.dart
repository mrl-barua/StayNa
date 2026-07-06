import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/async_states.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../my_room/application/my_room_providers.dart';

/// Resolves the signed-in tenant's own tenancy id via [myRoomProvider] for
/// ordering screens reached without their `extra` (a cold deep link or
/// notification tap), with the standard loading/error treatment. [title]
/// keeps the app bar stable while resolving.
class ResolveMyTenancy extends ConsumerWidget {
  const ResolveMyTenancy({
    super.key,
    required this.title,
    required this.builder,
  });

  final String title;
  final Widget Function(String tenancyId) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myRoom = ref.watch(myRoomProvider);
    return myRoom.when(
      loading: () => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const SkeletonList(rows: 4),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(myRoomProvider),
        ),
      ),
      data: (room) => room == null
          ? Scaffold(
              appBar: AppBar(title: Text(title)),
              body: const EmptyStateView(
                icon: Icons.night_shelter_outlined,
                title: 'No active room',
                message: 'Your account is not linked to a room right now. '
                    'Contact your boarding house owner.',
              ),
            )
          : builder(room.id),
    );
  }
}
