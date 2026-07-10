import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../theme/app_colors.dart';

/// Tail of a cursor-paginated list (the payments-history treatment, shared):
/// a spinner while a page is in flight, an explicit "Load more" button while
/// pages remain (a retry treatment when the last page fetch failed), or a
/// subtle end-of-list marker.
class LoadMoreFooter extends StatelessWidget {
  const LoadMoreFooter({
    super.key,
    required this.hasMore,
    required this.loading,
    required this.failed,
    required this.onLoadMore,
    this.noun,
  });

  final bool hasMore;
  final bool loading;
  final bool failed;
  final VoidCallback onLoadMore;

  /// Localized plural noun for the copy, e.g. `context.l10n.nounBills` →
  /// "Couldn't load more bills" / "No more bills". Defaults to "items".
  final String? noun;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    final noun = this.noun ?? l10n.nounItems;
    if (loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }
    if (hasMore) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        child: Column(
          children: [
            if (failed) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 16, color: colors.danger),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      l10n.commonLoadMoreFailed(noun),
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall!
                          .copyWith(color: colors.danger),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
            ],
            Center(
              child: TextButton.icon(
                onPressed: onLoadMore,
                icon: Icon(failed ? Icons.refresh : Icons.expand_more),
                label: Text(
                    failed ? l10n.commonRetryShort : l10n.commonLoadMore),
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      child: Center(
        child: Text(
          l10n.commonNoMore(noun),
          style: Theme.of(context)
              .textTheme
              .labelSmall!
              .copyWith(color: colors.textSecondary),
        ),
      ),
    );
  }
}
