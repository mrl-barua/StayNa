import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/auth_image.dart';
import '../../auth/application/auth_controller.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).valueOrNull;
    final colors = context.colors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          if (user != null)
            IconButton(
              tooltip: 'Edit profile',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push('/profile/edit', extra: user),
            ),
          const NotificationBell(),
        ],
      ),
      body: ListView(
        children: [
          const SizedBox(height: 24),
          Center(
            child: ClipOval(
              child: SizedBox(
                width: 80,
                height: 80,
                child: user?.avatarPath != null
                    ? AuthImage(path: user!.avatarPath!)
                    : ColoredBox(
                        color: colors.accent,
                        child: Center(
                          child: Text(
                            (user?.name.isNotEmpty ?? false)
                                ? user!.name[0].toUpperCase()
                                : '?',
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall!
                                .copyWith(color: Colors.white),
                          ),
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            user?.name ?? '',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            user?.email ?? '',
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodyMedium!
                .copyWith(color: colors.textSecondary),
          ),
          if (user?.phone != null && user!.phone!.isNotEmpty)
            Text(
              user.phone!,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium!
                  .copyWith(color: colors.textSecondary),
            ),
          const SizedBox(height: 24),
          ListTile(
            leading: Icon(Icons.palette_outlined, color: colors.textPrimary),
            title: const Text('Appearance'),
            trailing: Icon(Icons.chevron_right, color: colors.textSecondary),
            onTap: () => context.push('/appearance'),
          ),
          Divider(height: 1, color: colors.divider),
          // destructive action separated from regular items (MASTER.md)
          const SizedBox(height: 24),
          ListTile(
            leading: Icon(Icons.logout, color: colors.danger),
            title: Text(
              'Log out',
              style: Theme.of(context)
                  .textTheme
                  .bodyLarge!
                  .copyWith(color: colors.danger),
            ),
            onTap: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Log out?'),
                  content: const Text('You can log back in any time.'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(
                        'Log out',
                        style: TextStyle(color: colors.danger),
                      ),
                    ),
                  ],
                ),
              );
              if (confirmed == true) {
                await ref.read(authControllerProvider.notifier).logout();
              }
            },
          ),
        ],
      ),
    );
  }
}
