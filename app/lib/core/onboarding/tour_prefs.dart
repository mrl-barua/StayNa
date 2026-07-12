import 'package:shared_preferences/shared_preferences.dart';

/// Local, per-user, per-screen "has this screen's coach-mark tour been seen"
/// flags (IMPROVEMENTS.md §2). Keys: `tour_seen_{userId}_{screenId}`. Purely
/// on-device via shared_preferences — no backend, no cross-device sync.
abstract final class TourPrefs {
  static String _prefix(String userId) => 'tour_seen_${userId}_';

  static String _key(String userId, String screenId) =>
      '${_prefix(userId)}$screenId';

  static Future<bool> isSeen(String userId, String screenId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_key(userId, screenId)) ?? false;
  }

  static Future<void> markSeen(String userId, String screenId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key(userId, screenId), true);
  }

  /// "Replay app tour" (Profile): clears every `tour_seen_{userId}_*` flag for
  /// the signed-in user, so each toured screen's tour fires again lazily the
  /// next time it's visited.
  static Future<void> resetAll(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final prefix = _prefix(userId);
    final keys = prefs.getKeys().where((k) => k.startsWith(prefix)).toList();
    for (final key in keys) {
      await prefs.remove(key);
    }
  }
}
