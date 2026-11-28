import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';

import '../../l10n/l10n.dart';
import '../theme/app_colors.dart';
import '../utils/haptics.dart';

/// Swipe shortcuts per DESIGN.md: swipe right reveals Edit (accent), swipe
/// left reveals the row's destructive action (danger). A full swipe fires the
/// same handler as tapping the revealed button. Swipes never replace visible
/// UI — every handler must also be reachable through a button/sheet/menu, and
/// destructive handlers must open their own confirm flow.
class SwipeActions extends StatelessWidget {
  const SwipeActions({
    super.key,
    required this.id,
    required this.child,
    this.onEdit,
    this.onDestructive,
    this.editLabel,
    this.editIcon = Icons.edit_outlined,
    this.destructiveLabel,
    this.destructiveIcon = Icons.delete_outline,
  });

  /// Stable identity for the row (Slidable requires a key for full-swipe).
  final String id;
  final Widget child;

  /// Right-swipe (non-destructive) handler — Edit by default, but any
  /// reversible shortcut (e.g. Mark read) by overriding [editLabel]/[editIcon].
  final VoidCallback? onEdit;
  final VoidCallback? onDestructive;

  /// Localized labels; null falls back to "Edit" / "Delete" (`context.l10n`).
  final String? editLabel;
  final IconData editIcon;
  final String? destructiveLabel;
  final IconData destructiveIcon;

  ActionPane _pane({
    required VoidCallback handler,
    required Color color,
    required Color foreground,
    required IconData icon,
    required String label,
  }) {
    void fire() {
      Haptics.impact();
      handler();
    }

    return ActionPane(
      motion: const DrawerMotion(),
      extentRatio: 0.28,
      // Full swipe runs the handler; returning false snaps the row back —
      // rows are removed by data refresh, never by dismissal animation.
      dismissible: DismissiblePane(
        confirmDismiss: () async {
          fire();
          return false;
        },
        onDismissed: () {},
      ),
      children: [
        SlidableAction(
          onPressed: (_) => fire(),
          backgroundColor: color,
          foregroundColor: foreground,
          icon: icon,
          label: label,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Slidable(
      key: ValueKey('swipe-$id'),
      groupTag: 'swipe-actions',
      startActionPane: onEdit == null
          ? null
          : _pane(
              handler: onEdit!,
              color: colors.accent,
              foreground: colors.onAccent,
              icon: editIcon,
              label: editLabel ?? context.l10n.commonEdit,
            ),
      endActionPane: onDestructive == null
          ? null
          : _pane(
              handler: onDestructive!,
              color: colors.dangerSolid,
              foreground: Colors.white,
              icon: destructiveIcon,
              label: destructiveLabel ?? context.l10n.commonDelete,
            ),
      child: child,
    );
  }
}

/// Wrap a list so at most one row's actions are open at a time.
class SwipeActionsGroup extends StatelessWidget {
  const SwipeActionsGroup({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SlidableAutoCloseBehavior(child: child);
  }
}
