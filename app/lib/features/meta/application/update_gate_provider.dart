import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/package_info.dart';
import '../../branding/application/branding_providers.dart';
import '../data/meta_repository.dart';
import '../domain/update_gate.dart';

/// SharedPreferences key: the latestBuild the optional prompt was last shown
/// for, so each version prompts at most once.
const updatePromptedBuildKey = 'update_prompted_build';

/// Resolves the update-gate decision once per app run: fetches
/// GET /meta/app-version, compares against the running build number, and
/// consults the last-prompted cache for the optional prompt.
///
/// Failure-silent by design — offline, a down server, or a weird payload all
/// resolve to [UpdateGateDecision.none]; the gate must never add a startup
/// failure mode of its own. keepAlive so a required gate can't be dodged by
/// provider disposal, and so the check doesn't re-fire on rebuilds.
final updateGateProvider = FutureProvider<UpdateGateDecision>((ref) async {
  try {
    final info = await ref.watch(metaRepositoryProvider).fetchAppVersion();
    final pkg = await ref.watch(packageInfoProvider.future);
    final prefs = ref.watch(sharedPrefsProvider);
    return decideUpdateGate(
      currentBuild: int.tryParse(pkg.buildNumber.trim()),
      info: info,
      lastPromptedBuild: prefs.getInt(updatePromptedBuildKey),
    );
  } catch (_) {
    return UpdateGateDecision.none;
  }
});
