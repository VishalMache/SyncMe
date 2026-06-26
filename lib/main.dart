import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app.dart';
import 'core/constants/supabase_constants.dart';
import 'core/services/hive_service.dart';
import 'core/services/foreground_location_service.dart';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';

// Must be top-level — handles FCM messages when app is terminated/background
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  // SOS and room event processing happens here when app is killed
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Required for flutter_foreground_task v8+
  FlutterForegroundTask.initCommunicationPort();

  // Load .env if available (for local dev), but don't fail if missing (production)
  try {
    await dotenv.load(fileName: ".env");
  } catch (_) {
    // .env not found - using hardcoded constants
  }

  // 1. Firebase — must be first
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  // Initialize Crashlytics
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  // 2. Supabase
  await Supabase.initialize(
    url: SupabaseConstants.supabaseUrl,
    anonKey: SupabaseConstants.supabaseAnonKey,
  );

  // 3. Hive — local cache for location + chat queue + prefs
  await HiveService.init();

  // 4. Foreground Service — handles location sharing when app is in background
  ForegroundLocationService.initialize();

  // ── Debug: verify Supabase credentials are loaded correctly ──
  if (kDebugMode) {
    debugPrint('🔑 URL: ${SupabaseConstants.supabaseUrl}');
    debugPrint('🔑 KEY LENGTH: ${SupabaseConstants.supabaseAnonKey.length}');
  }

  runApp(const SyncMeApp());
}