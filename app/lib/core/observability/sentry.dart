import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// DSN is injected at build time, e.g.
///   flutter run --dart-define=SENTRY_DSN=https://...@oXXX.ingest.sentry.io/YYY
/// The local/dev default is the empty string, which keeps Sentry a no-op (no
/// init, no network, no console spam) — mirroring the backend's env-gated setup
/// in `backend/src/common/sentry.ts`.
const _sentryDsn = String.fromEnvironment('SENTRY_DSN');

/// True only when a non-empty DSN was supplied at build time.
bool get sentryEnabled => _sentryDsn.isNotEmpty;

/// Resolves the reporting environment so events from prod vs. staging vs. local
/// builds stay separable in Sentry, matching the backend convention of a single
/// `environment` string. Overridable via `--dart-define=SENTRY_ENVIRONMENT=...`.
String get _environment {
  const override = String.fromEnvironment('SENTRY_ENVIRONMENT');
  if (override.isNotEmpty) return override;
  return kReleaseMode ? 'production' : 'development';
}

/// Runs [appRunner], wiring Sentry crash/error reporting around it **only** when
/// a [SENTRY_DSN] was provided at build time. With an empty DSN this is a plain
/// pass-through: it just calls [appRunner] and never touches the Sentry SDK.
///
/// When enabled, `SentryFlutter.init` (via [appRunner]) installs the zone guard,
/// `FlutterError.onError`, and `PlatformDispatcher.instance.onError` handlers for
/// us — so callers must NOT set those themselves to avoid double-reporting.
Future<void> runWithSentry(Future<void> Function() appRunner) async {
  if (!sentryEnabled) {
    // Local/dev no-op path: behave exactly like a bare `await appRunner()`.
    await appRunner();
    return;
  }

  await SentryFlutter.init(
    (options) {
      options.dsn = _sentryDsn;
      options.environment = _environment;
      // A modest perf-trace sample; error capture is always on.
      options.tracesSampleRate = 0.2;
      // Never auto-attach user IP / device identifiers as PII. We also never
      // call Sentry.configureScope to set a user, so no email/auth identity
      // leaves the device.
      options.sendDefaultPii = false;
      // Defence in depth: scrub any bearer token / auth header that could ride
      // along on an HTTP or manually-added breadcrumb before it is recorded.
      options.beforeBreadcrumb = _scrubBreadcrumb;
    },
    appRunner: appRunner,
  );
}

const _sensitiveKeys = {
  'authorization',
  'access_token',
  'refresh_token',
  'token',
  'set-cookie',
  'cookie',
};

/// Strips sensitive auth material (bearer tokens, Authorization headers,
/// access/refresh tokens) from a breadcrumb's `data` map in place. Returns the
/// (possibly rewritten) breadcrumb, or the original when there is nothing to
/// scrub. `Breadcrumb.data` is mutable, so we assign directly to the instance.
Breadcrumb? _scrubBreadcrumb(Breadcrumb? breadcrumb, Hint hint) {
  final data = breadcrumb?.data;
  if (breadcrumb == null || data == null || data.isEmpty) return breadcrumb;

  breadcrumb.data = data.map((key, value) {
    if (_sensitiveKeys.contains(key.toLowerCase())) {
      return MapEntry(key, '[Filtered]');
    }
    // One level of nesting (e.g. a `headers` map) so an `Authorization` header
    // nested under `headers` is filtered too.
    if (value is Map) return MapEntry(key, _scrubMap(value));
    return MapEntry(key, value);
  });
  return breadcrumb;
}

Map<String, dynamic> _scrubMap(Map<dynamic, dynamic> source) {
  return source.map((key, value) {
    final k = key.toString();
    if (_sensitiveKeys.contains(k.toLowerCase())) {
      return MapEntry(k, '[Filtered]');
    }
    return MapEntry(k, value);
  });
}
