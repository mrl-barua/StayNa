import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/router/bubble_transition.dart';
import 'core/theme/app_theme.dart';

void main() {
  runApp(const ProviderScope(child: BoardingHouseApp()));
}

class BoardingHouseApp extends ConsumerWidget {
  const BoardingHouseApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Boarding House',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      routerConfig: ref.watch(routerProvider),
      // Record where the user last touched down so route transitions can
      // originate a bubble reveal from the tap point. Translucent so it never
      // consumes the gesture.
      builder: (context, child) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (event) => TapOrigin.last = event.position,
        child: child,
      ),
    );
  }
}
