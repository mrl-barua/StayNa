import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../branding/application/branding_providers.dart';
import '../application/update_gate_provider.dart';
import '../domain/update_gate.dart';

/// Wraps the app (in MaterialApp.builder, so it covers every route including
/// login) with the update gate:
///
/// - required → replaces the whole app with [UpdateRequiredScreen];
/// - optional → shows a one-time-per-version dismissable MaterialBanner;
/// - none / still loading / failed → renders [child] untouched, so the check
///   never delays or breaks startup.
class UpdateGateShell extends ConsumerStatefulWidget {
  const UpdateGateShell({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<UpdateGateShell> createState() => _UpdateGateShellState();
}

class _UpdateGateShellState extends ConsumerState<UpdateGateShell> {
  /// Latches after the optional banner is shown so rebuilds don't re-show it.
  bool _prompted = false;

  Future<void> _openUrl(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } on Exception {
      // Best effort — a device with no browser just stays on the screen.
    }
  }

  void _maybeShowPrompt(UpdateGateDecision decision) {
    if (_prompted || decision.kind != UpdateGateKind.optional) return;
    _prompted = true;
    // Remember which latestBuild was prompted so THIS version never prompts
    // again (a newer latestBuild later will).
    final latest = decision.latestBuild;
    if (latest != null) {
      ref.read(sharedPrefsProvider).setInt(updatePromptedBuildKey, latest);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger == null) return;
      messenger.showMaterialBanner(
        MaterialBanner(
          content: const Text(
            'A new version of StayNa is available.',
          ),
          leading: const Icon(Icons.system_update_alt),
          actions: [
            TextButton(
              onPressed: messenger.hideCurrentMaterialBanner,
              child: const Text('Later'),
            ),
            if (decision.url != null)
              TextButton(
                onPressed: () {
                  messenger.hideCurrentMaterialBanner();
                  _openUrl(decision.url!);
                },
                child: const Text('Update'),
              ),
          ],
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final decision = ref.watch(updateGateProvider).valueOrNull;
    if (decision != null) {
      if (decision.kind == UpdateGateKind.required) {
        return UpdateRequiredScreen(url: decision.url);
      }
      _maybeShowPrompt(decision);
    }
    return widget.child;
  }
}

/// Blocking full-screen gate for builds below the server's minimum: the app
/// is unusable until updated (the backend has moved past this build's
/// contracts). Replaces the router entirely, so no route can bypass it.
class UpdateRequiredScreen extends StatelessWidget {
  const UpdateRequiredScreen({super.key, this.url});

  final String? url;

  Future<void> _open() async {
    final target = url;
    if (target == null) return;
    try {
      await launchUrl(Uri.parse(target), mode: LaunchMode.externalApplication);
    } on Exception {
      // Best effort.
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.system_update_alt,
                      size: 56, color: colors.accent),
                  const SizedBox(height: 24),
                  Text(
                    'Update required',
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'This version of StayNa is no longer supported. '
                    'Please update to the latest version to continue.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium!
                        .copyWith(color: colors.textSecondary),
                  ),
                  const SizedBox(height: 32),
                  if (url != null)
                    FilledButton.icon(
                      onPressed: _open,
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Get the update'),
                    )
                  else
                    Text(
                      'Install the latest version from where you got the app.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall!
                          .copyWith(color: colors.textSecondary),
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
