import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api/api_client.dart';
import '../../../core/onboarding/tour_prefs.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/file_share.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/package_info.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/auth_image.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/section_widgets.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/auth_user.dart';
import '../../my_room/application/my_room_providers.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';
import '../../statements/data/statements_repository.dart';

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
        SnackBar(content: Text(context.l10n.profileTourReset)),
      );
    }
  }

  Future<void> _logOut(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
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
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(authControllerProvider);
    final user = userAsync.valueOrNull;
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.profileTitle,
        root: true,
        actions: [
          if (user != null)
            Center(
              child: AppButton(
                kind: AppButtonKind.plain,
                // Short label: the title and the owner's bell share the row.
                label: l10n.commonEdit,
                onPressed: () => context.push('/profile/edit', extra: user),
              ),
            ),
          // The tenant shell has an Alerts tab; the bell is the owner's
          // only notification surface.
          if (user?.role == UserRole.owner) const NotificationBell(),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          Insets.lg,
          Insets.sm,
          Insets.lg,
          navBarInset(context),
        ),
        children: [
          // Header reflects the /auth/me load state: a skeleton while it
          // resolves, an inline error if it fails, the profile once loaded.
          userAsync.when(
            loading: () => const _ProfileHeaderSkeleton(),
            error: (error, _) => AppCard(
              padding: const EdgeInsets.symmetric(vertical: Insets.sm),
              child: SectionError(
                error: error,
                onRetry: () =>
                    ref.read(authControllerProvider.notifier).refreshUser(),
              ),
            ),
            data: (user) => user == null
                ? const SizedBox.shrink()
                : _ProfileHeader(user: user),
          ),
          Gaps.h12,
          _Group(
            children: [
              // Soft verification nudge: shown until the email is verified,
              // never blocking. Opens the same verify screen the registration
              // flow uses (which also offers "Wrong email?" → change email).
              if (user != null && !user.emailVerified)
                ListRow(
                  title: l10n.profileEmailNotVerified,
                  subtitle: l10n.profileVerifyNudge,
                  chevron: true,
                  onTap: () => context.push('/verify-email'),
                ),
              ListRow(
                title: l10n.profileAppearance,
                chevron: true,
                onTap: () => context.push('/appearance'),
              ),
              ListRow(
                title: l10n.changePasswordTitle,
                chevron: true,
                onTap: () => context.push('/profile/change-password'),
              ),
              if (user?.role == UserRole.tenant) const _TenantStatementRows(),
            ],
          ),
          Gaps.h12,
          _Group(
            children: [
              ListRow(
                title: l10n.profileHelpSupport,
                subtitle: 'hello@stayna.app',
                chevron: true,
                onTap: () => _openExternal(
                  context,
                  Uri(scheme: 'mailto', path: 'hello@stayna.app'),
                ),
              ),
              ListRow(
                title: l10n.faqTitle,
                chevron: true,
                onTap: () => context.push('/faq'),
              ),
              ListRow(
                title: l10n.profileTerms,
                chevron: true,
                onTap: () => _openExternal(
                  context,
                  Uri.parse('https://stayna.app/terms'),
                ),
              ),
              ListRow(
                title: l10n.profilePrivacy,
                chevron: true,
                onTap: () => _openExternal(
                  context,
                  Uri.parse('https://stayna.app/privacy'),
                ),
              ),
              ListRow(
                title: l10n.profileReplayTour,
                subtitle: l10n.profileReplayTourSubtitle,
                chevron: true,
                onTap:
                    user == null ? null : () => _replayTour(context, user.id),
              ),
              ListRow(
                title: l10n.profileAbout,
                // Resolves to "StayNa 1.0.0 (1)" once PackageInfo loads.
                subtitle: ref.watch(packageInfoProvider).when(
                      loading: () => '…',
                      error: (_, __) => l10n.appTitle,
                      data: (info) => '${l10n.appTitle} ${info.version} '
                          '(${info.buildNumber})',
                    ),
              ),
            ],
          ),
          Gaps.h24,
          AppButton(
            kind: AppButtonKind.plain,
            label: l10n.commonLogOut,
            onPressed: () => _logOut(context, ref),
          ),
          Gaps.h12,
          // Google Play requires in-app account deletion. The button only
          // opens the dedicated confirm screen — password + type-to-confirm
          // live there, along with the consequences explainer.
          AppButton(
            kind: AppButtonKind.danger,
            label: l10n.deleteAccountTitle,
            onPressed: () => context.push('/profile/delete-account'),
          ),
        ],
      ),
    );
  }
}

/// One card of rows.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: Insets.sm),
      child: Column(children: children),
    );
  }
}

/// The tenant's two statement entries, same as the Bills header: the on-screen
/// statement (403s gracefully there when the owner isn't on Pro) and the free
/// PDF download. Hidden while the tenancy is unknown.
class _TenantStatementRows extends ConsumerStatefulWidget {
  const _TenantStatementRows();

  @override
  ConsumerState<_TenantStatementRows> createState() =>
      _TenantStatementRowsState();
}

class _TenantStatementRowsState extends ConsumerState<_TenantStatementRows> {
  bool _downloading = false;

  Future<void> _download(String tenancyId) async {
    setState(() => _downloading = true);
    try {
      final bytes =
          await ref.read(statementsRepositoryProvider).myStatementPdf(tenancyId);
      await shareBytes(
        bytes: bytes,
        filename: 'statement.pdf',
        mimeType: 'application/pdf',
      );
    } catch (e) {
      if (!mounted) return;
      Haptics.warning();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(apiErrorMessage(e, context.l10n))),
      );
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tenancyId = ref.watch(myRoomProvider).valueOrNull?.id;
    if (tenancyId == null) return const SizedBox.shrink();
    return Column(
      children: [
        ListRow(
          title: l10n.billsStatementOfAccountAction,
          chevron: true,
          onTap: () => context.push('/statement/$tenancyId'),
        ),
        ListRow(
          title: l10n.billsDownloadStatementTooltip,
          chevron: !_downloading,
          trailing: _downloading
              ? const SizedBox.square(
                  dimension: IconSizes.md,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : null,
          onTap: _downloading ? null : () => _download(tenancyId),
        ),
      ],
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.user});

  final AuthUser user;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted =
        text.bodyMedium!.copyWith(color: context.colors.textSecondary);
    return AppCard(
      child: Row(
        children: [
          if (user.avatarPath != null)
            ClipOval(
              child: SizedBox.square(
                dimension: Sizes.avatarLg,
                child: AuthImage(
                  path: user.avatarPath!,
                  cacheWidth: Sizes.avatarLg.toInt(),
                ),
              ),
            )
          else
            AppAvatar(name: user.name, size: Sizes.avatarLg, self: true),
          Gaps.w16,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user.name, style: text.titleLarge),
                Gaps.h4,
                Text(user.email, style: muted),
                if (user.phone != null && user.phone!.isNotEmpty)
                  Text(user.phone!, style: muted),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Pulsing placeholder for the avatar + name/email while /auth/me resolves, so
/// the fields never silently render blank.
class _ProfileHeaderSkeleton extends StatelessWidget {
  const _ProfileHeaderSkeleton();

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      child: Row(
        children: [
          SkeletonBox(
            width: Sizes.avatarLg,
            height: Sizes.avatarLg,
            radius: Sizes.avatarLg / 2,
          ),
          Gaps.w16,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(width: 140),
              Gaps.h8,
              SkeletonBox(width: 180, height: 12),
            ],
          ),
        ],
      ),
    );
  }
}
