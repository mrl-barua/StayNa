import 'package:flutter/foundation.dart';

/// GET /meta/app-version payload: every field null when the server has no
/// gate configured (or served something unparseable).
@immutable
class AppVersionInfo {
  const AppVersionInfo({this.minBuild, this.latestBuild, this.url});

  /// Tolerant parse: only plain positive integers count as build gates and
  /// only http(s) strings count as a download URL — anything else (missing
  /// keys, nulls, junk types) degrades to null so a malformed payload can
  /// never lock the app out.
  factory AppVersionInfo.fromJson(Map<String, dynamic> json) =>
      AppVersionInfo(
        minBuild: _asBuild(json['minBuild']),
        latestBuild: _asBuild(json['latestBuild']),
        url: _asUrl(json['url']),
      );

  /// Builds below this must update (blocking gate).
  final int? minBuild;

  /// Builds below this see a one-time dismissable prompt.
  final int? latestBuild;

  /// Where "Update now" sends the user; null hides the button.
  final String? url;

  static int? _asBuild(Object? value) {
    final n = switch (value) {
      int v => v,
      String v => int.tryParse(v.trim()),
      _ => null,
    };
    return n != null && n > 0 ? n : null;
  }

  static String? _asUrl(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || (!uri.isScheme('http') && !uri.isScheme('https'))) {
      return null;
    }
    return trimmed;
  }
}

enum UpdateGateKind {
  /// Up to date (or unknown build / no gate configured): show nothing.
  none,

  /// Below latestBuild: a one-time-per-latest-build dismissable prompt.
  optional,

  /// Below minBuild: blocking "Update required" screen.
  required,
}

/// The resolved gate decision the UI acts on.
@immutable
class UpdateGateDecision {
  const UpdateGateDecision(this.kind, {this.latestBuild, this.url});

  static const none = UpdateGateDecision(UpdateGateKind.none);

  final UpdateGateKind kind;

  /// The latestBuild this optional prompt is about — persisted after showing
  /// so the same version never prompts twice.
  final int? latestBuild;
  final String? url;
}

/// Pure decision function (unit-tested): compares the running [currentBuild]
/// against the served gates.
///
/// - Unknown current build (unparsable buildNumber) → never gate: a local
///   packaging quirk must not brick the app.
/// - Below [AppVersionInfo.minBuild] → required, always (no dismissal).
/// - Otherwise below [AppVersionInfo.latestBuild] → optional, unless
///   [lastPromptedBuild] shows this exact latest build was already prompted.
UpdateGateDecision decideUpdateGate({
  required int? currentBuild,
  required AppVersionInfo info,
  required int? lastPromptedBuild,
}) {
  if (currentBuild == null) return UpdateGateDecision.none;
  final min = info.minBuild;
  if (min != null && currentBuild < min) {
    return UpdateGateDecision(UpdateGateKind.required, url: info.url);
  }
  final latest = info.latestBuild;
  if (latest != null && currentBuild < latest && lastPromptedBuild != latest) {
    return UpdateGateDecision(
      UpdateGateKind.optional,
      latestBuild: latest,
      url: info.url,
    );
  }
  return UpdateGateDecision.none;
}
