import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api/api_client.dart';
import '../../../core/onboarding/tour_prefs.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/package_info.dart';
import '../../../core/widgets/auth_image.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/auth_user.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  /// Opens an external target (mail app, browser); failures surface as a
  /// snackbar instead of a crash on devices with no handler.
  Future<void> _openExternal(BuildContext context, Uri uri) async {
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception {
      ok = false;
    }
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.profileCouldNotOpenLink)),
      );
    }
  }

  /// Clears every `tour_seen_*` flag for the signed-in user, so each toured
  /// screen's coach marks fire again lazily on its next visit.
  Future<void> _replayTour(BuildContext context, String userId) async {
    await TourPrefs.resetAll(userId);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Tour reset — it'll show again as you revisit each screen.",
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(authControllerProvider);
    final user = userAsync.valueOrNull;
    final colors = context.colors;
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.profileTitle),
        actions: [
          if (user != null)
            IconButton(
              tooltip: l10n.profileEditTitle,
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
          Gaps.h24,
          // Soft verification nudge: shown until the email is verified, never
          // blocking. Opens the same verify screen the registration flow uses
          // (which also offers "Wrong email?" → change email).
          if (user != null && !user.emailVerified) ...[
            ListTile(
              leading: Icon(
                Icons.mark_email_unread_outlined,
                color: colors.warning,
              ),
              title: Text(l10n.profileEmailNotVerified),
              subtitle: Text(l10n.profileVerifyNudge),
              trailing: Icon(Icons.chevron_right, color: colors.textSecondary),
              onTap: () => context.push('/verify-email'),
            ),
            Divider(height: 1, color: colors.divider),
          ],
          ListTile(
            leading: Icon(Icons.palette_outlined, color: colors.textPrimary),
            title: Text(l10n.profileAppearance),
            trailing: Icon(Icons.chevron_right, color: colors.textSecondary),
            onTap: () => context.push('/appearance'),
          ),
          Divider(height: 1, color: colors.divider),
          ListTile(
            leading: Icon(Icons.lock_outline, color: colors.textPrimary),
            title: Text(l10n.changePasswordTitle),
            trailing: Icon(Icons.chevron_right, color: colors.textSecondary),
            onTap: () => context.push('/profile/change-password'),
          ),
          Divider(height: 1, color: colors.divider),
          Gaps.h24,
          ListTile(
            leading: Icon(Icons.mail_outline, color: colors.textPrimary),
            title: Text(l10n.profileHelpSupport),
            subtitle: const Text('hello@stayna.app'),
            trailing: Icon(Icons.chevron_right, color: colors.textSecondary),
            onTap: () => _openExternal(
              context,
              Uri(scheme: 'mailto', path: 'hello@stayna.app'),
            ),
          ),
          Divider(height: 1, color: colors.divider),
          ListTile(
            leading: Icon(
              Icons.description_outlined,
              color: colors.textPrimary,
            ),
            title: Text(l10n.profileTerms),
            trailing: Icon(Icons.open_in_new, color: colors.textSecondary),
            onTap: () =>
                _openExternal(context, Uri.parse('https://stayna.app/terms')),
          ),
          Divider(height: 1, color: colors.divider),
          ListTile(
            leading: Icon(
              Icons.privacy_tip_outlined,
              color: colors.textPrimary,
            ),
            title: Text(l10n.profilePrivacy),
            trailing: Icon(Icons.open_in_new, color: colors.textSecondary),
            onTap: () =>
                _openExternal(context, Uri.parse('https://stayna.app/privacy')),
          ),
          Divider(height: 1, color: colors.divider),
          ListTile(
            leading: Icon(Icons.info_outline, color: colors.textPrimary),
            title: Text(l10n.profileAbout),
            // Resolves to "StayNa 1.0.0 (1)" once PackageInfo loads.
            subtitle: ref
                .watch(packageInfoProvider)
                .when(
                  loading: () => const Text('…'),
                  error: (_, __) => Text(l10n.appTitle),
                  data: (info) => Text(
                    '${info.appName} ${info.version} (${info.buildNumber})',
                  ),
                ),
          ),
          Divider(height: 1, color: colors.divider),
          ListTile(
            leading: Icon(Icons.tour_outlined, color: colors.textPrimary),
            title: const Text('Replay app tour'),
            subtitle: const Text('Show the guided tips again on each screen'),
            onTap: user == null ? null : () => _replayTour(context, user.id),
          ),
          Divider(height: 1, color: colors.divider),
          ListTile(
            leading: Icon(Icons.help_outline, color: colors.textPrimary),
            title: const Text('FAQs'),
            trailing: Icon(Icons.chevron_right, color: colors.textSecondary),
            onTap: () => context.push('/faq'),
          ),
          Divider(height: 1, color: colors.divider),
          // destructive action separated from regular items (MASTER.md)
          Gaps.h24,
          ListTile(
            leading: Icon(Icons.logout, color: colors.danger),
            title: Text(
              l10n.commonLogOut,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge!.copyWith(color: colors.danger),
            ),
            onTap: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(l10n.commonLogOutQuestion),
                  content: Text(l10n.profileLogOutBody),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(l10n.commonCancel),
                    ),
                    // Destructive confirm gets the filled danger treatment so
                    // the committing action reads as the button (MASTER.md).
                    FilledButton(
                      style: AppButtonStyles.dangerFilled(context),
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(l10n.commonLogOut),
                    ),
                  ],
                ),
              );
              if (confirmed == true) {
                await ref.read(authControllerProvider.notifier).logout();
              }
            },
          ),
          Divider(height: 1, color: colors.divider),
          // Google Play requires in-app account deletion. The row only opens
          // the dedicated confirm screen — password + type-to-confirm live
          // there, along with the consequences explainer.
          ListTile(
            leading: Icon(Icons.delete_forever_outlined, color: colors.danger),
            title: Text(
              l10n.deleteAccountTitle,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge!.copyWith(color: colors.danger),
            ),
            onTap: () => context.push('/profile/delete-account'),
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
        Gaps.h24,
        Center(
          child: ClipOval(
            child: SizedBox(
              width: 80,
              height: 80,
              child: user.avatarPath != null
                  ? AuthImage(path: user.avatarPath!, cacheWidth: 80)
                  : ColoredBox(
                      color: colors.accent,
                      child: Center(
                        child: Text(
                          user.name.isNotEmpty
                              ? user.name[0].toUpperCase()
                              : '?',
                          style: Theme.of(context).textTheme.headlineSmall!
                              .copyWith(color: Colors.white),
                        ),
                      ),
                    ),
            ),
          ),
        ),
        Gaps.h12,
        Text(
          user.name,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text(
          user.email,
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium!.copyWith(color: colors.textSecondary),
        ),
        if (user.phone != null && user.phone!.isNotEmpty)
          Text(
            user.phone!,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium!.copyWith(color: colors.textSecondary),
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
          Icon(
            Icons.person_off_outlined,
            size: 40,
            color: colors.textSecondary,
          ),
          const SizedBox(height: 12),
          Text(
            apiErrorMessage(error, context.l10n),
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium!.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: onRetry, child: Text(context.l10n.commonRetry)),
        ],
      ),
    );
  }
}
