import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/api/api_client.dart';
import 'core/observability/sentry.dart';
import 'core/router/app_router.dart';
import 'core/router/bubble_transition.dart';
import 'core/theme/app_theme.dart';
import 'features/branding/application/branding_providers.dart';
import 'features/notifications/presentation/notification_lifecycle.dart';

Future<void> main() async {
  // Wires crash/error reporting around the app ONLY when a SENTRY_DSN was
  // supplied at build time; with an empty DSN this is a plain pass-through that
  // just runs [_bootstrap] (see core/observability/sentry.dart). When enabled,
  // SentryFlutter.init installs the FlutterError.onError + PlatformDispatcher
  // handlers, so we don't set those ourselves.
  await runWithSentry(_bootstrap);
}

Future<void> _bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  // A release build pointing at the emulator-only default API host is a
  // misbuild — fail fast with an actionable error instead of shipping an app
  // that times out on every request. No-op in dev/profile.
  requireConfiguredApiBaseUrl();
  // Phone-first layouts: lock to portrait (Info.plist mirrors this on iPhone).
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // Load prefs before first paint so the saved brand + theme mode apply with no
  // flash; provided synchronously to the app via an override.
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      child: const BoardingHouseApp(),
    ),
  );
}

class BoardingHouseApp extends ConsumerWidget {
  const BoardingHouseApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ref.watch(resolvedColorsProvider);
    return MaterialApp.router(
      title: 'StayNa',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(colors.light, Brightness.light),
      darkTheme: AppTheme.build(colors.dark, Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
      // Record where the user last touched down so route transitions can
      // originate a bubble reveal from the tap point. Translucent so it never
      // consumes the gesture. Wrapped by the notification refresher so the
      // unread badge/list stay fresh on resume + a slow poll (push bridge).
      //
      // Clamp app-wide text scaling to [1.0, 1.3]× so an extreme OS font size
      // can't overflow layouts (the design's fixed-height bars, badges, and
      // single-line labels). Reads the MediaQuery the MaterialApp provides, so
      // it must wrap (be a child of) that — hence it sits inside `builder`.
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        minScaleFactor: 1.0,
        maxScaleFactor: 1.3,
        child: NotificationLifecycleRefresher(
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (event) => TapOrigin.last = event.position,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
