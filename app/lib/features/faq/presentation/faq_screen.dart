import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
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

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.faqTitle)),
      body: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: entries.length,
        separatorBuilder: (context, _) =>
            Divider(height: 0.5, color: context.colors.divider),
        itemBuilder: (context, index) {
          final entry = entries[index];
          final l10n = context.l10n;
          return ExpansionTile(
            title: Text(
              entry.question(l10n),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.answer(l10n),
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
