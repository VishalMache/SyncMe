import 'package:hive_flutter/hive_flutter.dart';

class HiveService {
  static const _keyOnboardingComplete = 'onboarding_complete';

  static Future<void> init() async {
    await Hive.initFlutter();
    await Hive.openBox<dynamic>('app_prefs');
    await Hive.openBox<dynamic>('chat_queue');
    // Boxes of earlier versions.
    await Hive.deleteBoxFromDisk('location_cache');
    await Hive.deleteBoxFromDisk('active_room');
  }

  static Box<dynamic> get appPrefs => Hive.box<dynamic>('app_prefs');
  static Box<dynamic> get chatQueue => Hive.box<dynamic>('chat_queue');

  static bool get isOnboardingComplete =>
      appPrefs.get(_keyOnboardingComplete, defaultValue: false) as bool;

  static Future<void> markOnboardingComplete() =>
      appPrefs.put(_keyOnboardingComplete, true);

  /// Removes everything that belongs to the user who signed out.
  static Future<void> clearUserData() async {
    final onboarded = isOnboardingComplete;
    await chatQueue.clear();
    await appPrefs.clear();
    if (onboarded) await markOnboardingComplete();
  }
}
