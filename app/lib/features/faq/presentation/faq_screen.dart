import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../l10n/l10n.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/auth_user.dart';
import '../data/faq_data.dart';
import '../domain/faq_entry.dart';

/// Shared FAQ surface for both roles (IMPROVEMENTS.md §2), reached from
/// Profile → FAQs. Filters the static [faqEntries] list by the signed-in
/// user's role, always keeping the role-agnostic ones.
class FaqScreen extends ConsumerWidget {
  const FaqScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authControllerProvider).valueOrNull?.role;
    final entries = [
      for (final entry in faqEntries)
        if (entry.audience == FaqAudience.both ||
            (role == UserRole.tenant && entry.audience == FaqAudience.tenant) ||
            (role == UserRole.owner && entry.audience == FaqAudience.owner))
          entry,
    ];
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final chevron = context.colors.textPrimary;

    return Scaffold(
      appBar: AppTopBar(title: l10n.faqTitle),
      body: ListView.separated(
        padding: EdgeInsets.fromLTRB(
          Insets.lg,
          Insets.sm,
          Insets.lg,
          navBarInset(context),
        ),
        itemCount: entries.length,
        separatorBuilder: (context, _) => Gaps.h12,
        itemBuilder: (context, index) {
          final entry = entries[index];
          return AppCard(
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              // Empty borders: the tile draws divider lines otherwise.
              shape: const Border(),
              collapsedShape: const Border(),
              iconColor: chevron,
              collapsedIconColor: chevron,
              tilePadding: const EdgeInsets.symmetric(
                horizontal: Insets.cardPad,
                vertical: Insets.xs,
              ),
              childrenPadding: const EdgeInsets.fromLTRB(
                Insets.cardPad,
                0,
                Insets.cardPad,
                Insets.cardPad,
              ),
              expandedAlignment: Alignment.centerLeft,
              title: Text(entry.question(l10n), style: text.titleMedium),
              children: [Text(entry.answer(l10n), style: text.bodyLarge)],
            ),
          );
        },
      ),
    );
  }
}
