import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';

import '../../features/auth/application/auth_controller.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'tour_prefs.dart';

// Re-exported so screens that build [TourStep]s only need this one import
// for `ContentAlign`/`ShapeLightFocus` too.
export 'package:tutorial_coach_mark/tutorial_coach_mark.dart'
    show ContentAlign, ShapeLightFocus;

/// One step of a screen's spotlight tour: the widget to highlight (via
/// [targetKey]) plus the copy shown beside it.
class TourStep {
  const TourStep({
    required this.targetKey,
    required this.title,
    required this.body,
    this.shape = ShapeLightFocus.RRect,
    this.align = ContentAlign.bottom,
  });

  /// The GlobalKey attached to the widget this step spotlights. Steps whose
  /// key isn't currently mounted are omitted (see [ScreenTour]).
  final GlobalKey targetKey;
  final String title;
  final String body;
  final ShapeLightFocus shape;
  final ContentAlign align;
}

/// Wraps a screen's content with a lazy, per-screen spotlight tour
/// (IMPROVEMENTS.md §2, `tutorial_coach_mark`). Individual screens only need
/// to give their target widgets a [GlobalKey] and wrap their built content in
/// a `ScreenTour(screenId: ..., steps: [...], child: ...)` — this widget owns
/// the rest of the lifecycle:
///
/// 1. On first mount, wait a frame so the [steps]' GlobalKeys are attached.
/// 2. Check the local "seen" flag for the signed-in user + this [screenId]
///    ([TourPrefs]); do nothing if already seen.
/// 3. Drop any step whose target isn't mounted. If none are mounted, do
///    nothing at all — and, importantly, do NOT mark the screen seen, so the
///    tour is attempted again the next time the screen is visited (e.g. once
///    its list has content).
/// 4. Show the coach mark over the remaining steps. Finishing OR skipping the
///    tour both mark the screen seen.
class ScreenTour extends ConsumerStatefulWidget {
  const ScreenTour({
    super.key,
    required this.screenId,
    required this.steps,
    required this.child,
  });

  /// Stable id for this screen, e.g. `t_bills`. Used in the local pref key.
  final String screenId;
  final List<TourStep> steps;
  final Widget child;

  @override
  ConsumerState<ScreenTour> createState() => _ScreenTourState();
}

class _ScreenTourState extends ConsumerState<ScreenTour> {
  TutorialCoachMark? _coachMark;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeStart());
  }

  @override
  void dispose() {
    // Just tears down any still-showing overlay (e.g. the user navigated away
    // mid-tour) — does NOT mark the screen seen; only finishing or skipping
    // through the card's own buttons does that.
    _coachMark?.removeOverlayEntry();
    super.dispose();
  }

  Future<void> _maybeStart() async {
    if (!mounted) return;
    final userId = ref.read(authControllerProvider).valueOrNull?.id;
    if (userId == null) return;
    if (await TourPrefs.isSeen(userId, widget.screenId)) return;
    if (!mounted) return;

    final steps = [
      for (final step in widget.steps)
        if (step.targetKey.currentContext != null) step,
    ];
    // Nothing to point at yet (e.g. the list is still empty) — leave the
    // "seen" flag alone so this is retried on a later visit.
    if (steps.isEmpty) return;

    final coachMark = TutorialCoachMark(
      targets: _buildTargets(steps),
      hideSkip: true, // the card below renders its own Skip action
      paddingFocus: 6,
      opacityShadow: 0.82,
      onFinish: () => TourPrefs.markSeen(userId, widget.screenId),
      onSkip: () {
        TourPrefs.markSeen(userId, widget.screenId);
        return true;
      },
    );
    _coachMark = coachMark;
    coachMark.show(context: context);
  }

  List<TargetFocus> _buildTargets(List<TourStep> steps) {
    return [
      for (var i = 0; i < steps.length; i++)
        TargetFocus(
          identify: '${widget.screenId}_$i',
          keyTarget: steps[i].targetKey,
          shape: steps[i].shape,
          radius: AppRadius.card,
          enableOverlayTab: false,
          enableTargetTab: false,
          contents: [
            TargetContent(
              align: steps[i].align,
              builder: (content, controller) => _TourCard(
                step: i,
                total: steps.length,
                title: steps[i].title,
                body: steps[i].body,
                onSkip: controller.skip,
                onNext: controller.next,
              ),
            ),
          ],
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The card shown next to a spotlighted target: step counter, copy, and
/// Skip/Next (or "Got it" on the last step) actions.
class _TourCard extends StatelessWidget {
  const _TourCard({
    required this.step,
    required this.total,
    required this.title,
    required this.body,
    required this.onSkip,
    required this.onNext,
  });

  final int step;
  final int total;
  final String title;
  final String body;
  final VoidCallback onSkip;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final isLast = step == total - 1;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
      child: Container(
        padding: const EdgeInsets.all(Insets.lg),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppRadius.cardAll,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.24),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (total > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: Insets.xs),
                child: Text(
                  '${step + 1}/$total',
                  style: theme.textTheme.labelSmall!.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            Text(title, style: theme.textTheme.titleMedium),
            Gaps.h8,
            Text(
              body,
              style: theme.textTheme.bodyMedium!.copyWith(
                color: colors.textSecondary,
              ),
            ),
            Gaps.h16,
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: onSkip, child: const Text('Skip')),
                Gaps.w8,
                FilledButton(
                  onPressed: onNext,
                  child: Text(isLast ? 'Got it' : 'Next'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
