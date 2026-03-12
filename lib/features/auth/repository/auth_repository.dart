// ignore_for_file: use_null_aware_elements
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../model/user_model.dart';

class AuthRepository {
  final SupabaseClient _client = Supabase.instance.client;

  // ── 1. Sign in with Google ──────────────────────────────────────────────
  // Uses implicit flow (response_type=token) to skip exchangeCodeForSession
  // which was causing 401 Invalid API key errors during PKCE code exchange.
  Future<void> signInWithGoogle() async {
    await _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: 'com.syncup.app://login-callback/',
      authScreenLaunchMode: LaunchMode.externalApplication,
      queryParams: {
        'response_type': 'token', // implicit flow — no code exchange needed
      },
    );
  }

  // ── 1b. Complete sign-in ─────────────────────────────────────────────────
  // Called by AuthBloc after onAuthStateChange fires AuthChangeEvent.signedIn
  Future<UserModel> completeSignIn() async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('No authenticated user found');
    return _upsertUserRecord(user);
  }

  // ── 2. Sign out ─────────────────────────────────────────────────────────
  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  // ── 3. Get current user ─────────────────────────────────────────────────
  Future<UserModel?> getCurrentUser() async {
    final authUser = _client.auth.currentUser;
    if (authUser == null) return null;

    final response = await _client
        .from('users')
        .select()
        .eq('id', authUser.id)
        .maybeSingle();

    if (response == null) return null;

    debugPrint('🔄 GET_USER: raw = $response');
    return UserModel.fromJson(response);
  }

  // ── 4. Update profile ───────────────────────────────────────────────────
  Future<UserModel> updateProfile({
    String? displayName,
    String? phone,
    String? bio,
    String? avatarUrl,
  }) async {
    final uid = _requireUid();

    final updates = <String, dynamic>{
      'updated_at': DateTime.now().toUtc().toIso8601String(),
      if (displayName != null) 'display_name': displayName,
      if (phone != null) 'phone': phone,
      if (bio != null) 'bio': bio,
      if (avatarUrl != null) 'avatar_url': avatarUrl,
    };

    final response = await _client
        .from('users')
        .update(updates)
        .eq('id', uid)
        .select()
        .single();

    return UserModel.fromJson(response);
  }

  // ── 5. Upload avatar ────────────────────────────────────────────────────
  Future<String> uploadAvatar(File file) async {
    final uid = _requireUid();
    final path = '$uid/avatar.jpg';

    await _client.storage.from('avatars').upload(
          path,
          file,
          fileOptions: const FileOptions(
            upsert: true,
            contentType: 'image/jpeg',
          ),
        );

    final publicUrl = _client.storage.from('avatars').getPublicUrl(path);
    await updateProfile(avatarUrl: publicUrl);
    return publicUrl;
  }

  // ── 6. Update FCM token ─────────────────────────────────────────────────
  Future<void> updateFcmToken(String token) async {
    await _client.functions.invoke(
      'update-fcm-token',
      body: {'fcm_token': token},
    );
  }

  // ── Private helpers ─────────────────────────────────────────────────────

  String _requireUid() {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw Exception('User not authenticated');
    return uid;
  }

  Future<UserModel> _upsertUserRecord(User authUser) async {
    final metadata = authUser.userMetadata ?? {};
    debugPrint('🔄 UPSERT: metadata = $metadata');

    try {
      final response = await _client.from('users').upsert(
        {
          'id': authUser.id,
          'google_uid': authUser.id,
          'email': authUser.email ?? '',
          'display_name': metadata['full_name'] ??
              metadata['name'] ??
              authUser.email ??
              'User',
          'avatar_url': metadata['avatar_url'] ?? metadata['picture'],
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'id',
        ignoreDuplicates: false,
      ).select().single();

      debugPrint('🔄 UPSERT: raw response = $response');
      final model = UserModel.fromJson(response);
      debugPrint('✅ UPSERT: parsed → ${model.email}');
      return model;
    } catch (e, stack) {
      debugPrint('❌ UPSERT FAILED: $e');
      debugPrint('❌ STACK: $stack');
      rethrow;
    }
  }
}