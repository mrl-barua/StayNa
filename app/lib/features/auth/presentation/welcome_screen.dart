import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../l10n/l10n.dart';
import '../../branding/application/branding_providers.dart';

/// SharedPreferences flag: the welcome screen has been shown once on this
/// device. The auth redirect sends signed-out users here until it is set.
const welcomeSeenKey = 'welcome_seen';

/// First-launch screen: what StayNa is and the two ways in.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;

    void open(String route) {
      ref.read(sharedPrefsProvider).setBool(welcomeSeenKey, true);
      context.push(route);
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Insets.lg,
                Insets.xxl,
                Insets.lg,
                28,
              ),
              child: Column(
                children: [
                  Text(
                    l10n.welcomeTitle,
                    textAlign: TextAlign.center,
                    style: text.displayMedium,
                  ),
                  Gaps.h12,
                  Text(
                    l10n.brandTagline,
                    textAlign: TextAlign.center,
                    style: text.bodyLarge,
                  ),
                  const Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: Insets.xl),
                      child: FittedBox(child: _Houses()),
                    ),
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: AppButton(
                      label: l10n.loginButton,
                      large: true,
                      onPressed: () => open('/login'),
                    ),
                  ),
                  Gaps.h12,
                  SizedBox(
                    width: double.infinity,
                    child: AppButton(
                      label: l10n.welcomeHaveInviteCode,
                      kind: AppButtonKind.plain,
                      large: true,
                      onPressed: () => open('/register'),
                    ),
                  ),
                  Gaps.h16,
                  Text(
                    l10n.welcomeFootnote,
                    textAlign: TextAlign.center,
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Decorative scene built from the system's own shapes: three rooms, two
/// doors. Purely ornamental, so it is hidden from screen readers.
class _Houses extends StatelessWidget {
  const _Houses();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    Widget block(Color color, double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(w * 0.28),
          ),
        );
    Widget door(Color color, Color knob, double w, double h) => Container(
          width: w,
          height: h,
          alignment: const Alignment(0.55, 0.1),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.vertical(top: Radius.circular(w / 2)),
          ),
          child: Container(
            width: w * 0.16,
            height: w * 0.16,
            decoration: ShapeDecoration(color: knob, shape: const CircleBorder()),
          ),
        );

    return ExcludeSemantics(
      child: SizedBox(
        width: 260,
        height: 240,
        child: Stack(
          children: [
            Positioned(right: 0, top: 0, child: block(c.accent, 130, 170)),
            Positioned(left: 0, bottom: 0, child: block(c.ink, 150, 196)),
            Positioned(
              left: 42,
              bottom: 0,
              child: door(c.butter, c.onButter, 66, 116),
            ),
            Positioned(right: 0, bottom: 0, child: block(c.butter, 116, 116)),
            Positioned(
              right: 34,
              bottom: 0,
              child: door(c.onButter, c.butter, 48, 70),
            ),
          ],
        ),
      ),
    );
  }
}
