import 'package:hive_flutter/hive_flutter.dart';

class HiveService {
  // Box names
  static const String _appPrefsBox = 'app_prefs';
  static const String _locationCacheBox = 'location_cache';
  static const String _chatQueueBox = 'chat_queue';

  // Preference keys
  static const String keyOnboardingComplete = 'onboarding_complete';

  // ── Init ────────────────────────────────────────────────────────────────
  static Future<void> init() async {
    await Hive.initFlutter();
    await Future.wait([
      Hive.openBox<dynamic>(_appPrefsBox),
      Hive.openBox<dynamic>(_locationCacheBox),
      Hive.openBox<dynamic>(_chatQueueBox),
      Hive.openBox<dynamic>('active_room'),
    ]);
  }

  // ── Box accessors ────────────────────────────────────────────────────────
  static Box<dynamic> get appPrefs => Hive.box<dynamic>(_appPrefsBox);
  static Box<dynamic> get locationCache => Hive.box<dynamic>(_locationCacheBox);
  static Box<dynamic> get chatQueue => Hive.box<dynamic>(_chatQueueBox);

  // ── Onboarding flag ──────────────────────────────────────────────────────
  static bool get isOnboardingComplete =>
      appPrefs.get(keyOnboardingComplete, defaultValue: false) as bool;

  static Future<void> markOnboardingComplete() async =>
      appPrefs.put(keyOnboardingComplete, true);

  // ── Location cache ───────────────────────────────────────────────────────
  static Future<void> cacheLocation(
          String userId, Map<String, dynamic> data) async =>
      locationCache.put('loc:$userId', data);

  static Map<String, dynamic>? getCachedLocation(String userId) {
    final raw = locationCache.get('loc:$userId');
    if (raw == null) return null;
    return Map<String, dynamic>.from(raw as Map);
  }
}