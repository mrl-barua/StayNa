import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/auth_image.dart';
import '../../../core/widgets/skeleton.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/auth_user.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(authControllerProvider);
    final user = userAsync.valueOrNull;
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
          // Header reflects the /auth/me load state: a skeleton while it
          // resolves, an inline error if it fails, the profile once loaded.
          userAsync.when(
            loading: () => const _ProfileHeaderSkeleton(),
            error: (error, _) => _ProfileHeaderError(
              error: error,
              onRetry: () =>
                  ref.read(authControllerProvider.notifier).refreshUser(),
            ),
            data: (user) => user == null
                ? const SizedBox.shrink()
                : _ProfileHeader(user: user),
          ),
          const SizedBox(height: 24),
          ListTile(
            leading: Icon(Icons.palette_outlined, color: colors.textPrimary),
            title: const Text('Appearance'),
            trailing: Icon(Icons.chevron_right, color: colors.textSecondary),
            onTap: () => context.push('/appearance'),
          ),
          Divider(height: 1, color: colors.divider),
          ListTile(
            leading: Icon(Icons.lock_outline, color: colors.textPrimary),
            title: const Text('Change password'),
            trailing: Icon(Icons.chevron_right, color: colors.textSecondary),
            onTap: () => context.push('/profile/change-password'),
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

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.user});

  final AuthUser user;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      children: [
        const SizedBox(height: 24),
        Center(
          child: ClipOval(
            child: SizedBox(
              width: 80,
              height: 80,
              child: user.avatarPath != null
                  ? AuthImage(path: user.avatarPath!)
                  : ColoredBox(
                      color: colors.accent,
                      child: Center(
                        child: Text(
                          user.name.isNotEmpty
                              ? user.name[0].toUpperCase()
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
          user.name,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text(
          user.email,
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .bodyMedium!
              .copyWith(color: colors.textSecondary),
        ),
        if (user.phone != null && user.phone!.isNotEmpty)
          Text(
            user.phone!,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodyMedium!
                .copyWith(color: colors.textSecondary),
          ),
      ],
    );
  }
}

/// Pulsing placeholder for the avatar + name/email while /auth/me resolves, so
/// the fields never silently render blank.
class _ProfileHeaderSkeleton extends StatelessWidget {
  const _ProfileHeaderSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        SizedBox(height: 24),
        SkeletonBox(width: 80, height: 80, radius: 40),
        SizedBox(height: 16),
        SkeletonBox(width: 140),
        SizedBox(height: 8),
        SkeletonBox(width: 180, height: 12),
      ],
    );
  }
}

/// Inline error with retry when /auth/me fails, instead of a blank header.
class _ProfileHeaderError extends StatelessWidget {
  const _ProfileHeaderError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 8),
      child: Column(
        children: [
          Icon(Icons.person_off_outlined, size: 40, color: colors.textSecondary),
          const SizedBox(height: 12),
          Text(
            apiErrorMessage(error),
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodyMedium!
                .copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
