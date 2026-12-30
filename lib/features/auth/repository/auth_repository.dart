import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/hive_service.dart';
import '../../../core/utils/api_errors.dart';
import '../model/user_model.dart';

class AuthRepository {
  static const _cacheKey = 'current_user';
  final SupabaseClient _client = Supabase.instance.client;

  /// Opens the browser. The sign-in completes through the callback link.
  Future<void> signInWithGoogle() => _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: 'com.syncup.app://login-callback/',
        authScreenLaunchMode: LaunchMode.externalApplication,
      );

  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (e) {
      // The login is already removed from this phone at this point.
      debugPrint('Server did not confirm the sign-out: $e');
    }
  }

  Future<void> deleteAccount() => _client.functions.invoke('delete-account');

  /// Route points that never reached the server.
  Future<void> deleteSavedRoutes() => Hive.deleteBoxFromDisk('route_outbox');

  /// The signed-in user's profile, or null when nobody is signed in.
  /// Works offline with the last known profile. Creates it on first sign-in.
  Future<UserModel?> getCurrentUser() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    try {
      var row = await _fetch(user.id);
      if (row == null) {
        final data = user.userMetadata ?? {};
        final now = DateTime.now().toUtc().toIso8601String();
        // An existing profile is never overwritten.
        await _client.from('users').upsert({
          'id': user.id,
          'google_uid': user.id,
          'email': user.email ?? '',
          'display_name': data['full_name'] ?? data['name'] ?? 'Explorer',
          'avatar_url': data['avatar_url'] ?? data['picture'],
          'created_at': now,
          'updated_at': now,
        }, onConflict: 'id', ignoreDuplicates: true);
        row = await _fetch(user.id);
      }
      return _remember(UserModel.fromJson(row!));
    } catch (e) {
      final cached = HiveService.appPrefs.get(_cacheKey) as String?;
      if (cached != null) {
        final known = UserModel.fromJson(jsonDecode(cached));
        if (known.id == user.id) return known;
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>?> _fetch(String id) =>
      _client.from('users').select().eq('id', id).maybeSingle();

  UserModel _remember(UserModel user) {
    HiveService.appPrefs.put(_cacheKey, jsonEncode(user.toJson()));
    return user;
  }

  Future<UserModel> _update(Map<String, dynamic> changes) async {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw const RuleException('not_signed_in');
    final row = await _client
        .from('users')
        .update({
          ...changes,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', id)
        .select()
        .single();
    return _remember(UserModel.fromJson(row));
  }

  /// A null [phone] or [bio] clears it.
  Future<UserModel> updateProfile({
    required String displayName,
    required String? phone,
    required String? bio,
  }) =>
      _update({'display_name': displayName, 'phone': phone, 'bio': bio});

  Future<UserModel> uploadAvatar(File file) async {
    final path = '${_client.auth.currentUser!.id}/avatar.jpg';
    final bucket = _client.storage.from('avatars');
    await bucket.upload(path, file,
        fileOptions:
            const FileOptions(upsert: true, contentType: 'image/jpeg'));
    // The path stays the same, so the version makes phones load the new photo.
    final version = DateTime.now().millisecondsSinceEpoch;
    return _update({'avatar_url': '${bucket.getPublicUrl(path)}?v=$version'});
  }
}
