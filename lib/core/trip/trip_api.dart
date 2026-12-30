import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' show LocalStorage;

/// The login is gone, so the user has to sign in again.
class SignedOutException implements Exception {}

class ApiException implements Exception {
  final int status;
  ApiException(this.status);
  @override
  String toString() => 'ApiException($status)';
}

/// Calls the server without the Supabase client, which cannot run in the
/// background tracker.
class TripApi {
  static const _timeout = Duration(seconds: 15);

  final String url;
  final String anonKey;
  final Future<String> Function() token;
  final http.Client _http;

  TripApi({
    required this.url,
    required this.anonKey,
    required this.token,
    http.Client? client,
  }) : _http = client ?? http.Client();

  Future<http.Response> _post(String path, Map<String, dynamic> body) async =>
      _http
          .post(
            Uri.parse('$url$path'),
            headers: {
              'apikey': anonKey,
              'Authorization': 'Bearer ${await token()}',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(_timeout);

  Future<Map<String, dynamic>> rpc(
      String name, Map<String, dynamic> params) async {
    final res = await _post('/rest/v1/rpc/$name', params);
    if (res.statusCode != 200) throw ApiException(res.statusCode);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// Returns the reply, which holds `error` when the server refused for good.
  Future<Map<String, dynamic>> function(
      String name, Map<String, dynamic> body) async {
    final res = await _post('/functions/v1/$name', body);
    if (res.statusCode != 200 && res.statusCode != 403) {
      throw ApiException(res.statusCode);
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }
}

/// Provides a valid access token to the background tracker, renewing the
/// shared login when it is about to expire.
class BackgroundLogin {
  final String url;
  final String anonKey;
  final LocalStorage storage;
  final void Function() onRenewed;
  final http.Client _http;

  BackgroundLogin({
    required this.url,
    required this.anonKey,
    required this.storage,
    required this.onRenewed,
    http.Client? client,
  }) : _http = client ?? http.Client();

  Future<Map<String, dynamic>> _read() async {
    final raw = await storage.accessToken();
    if (raw == null) throw SignedOutException();
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<String> token() async {
    final session = await _read();
    final expires = session['expires_at'] as int? ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (expires - now > 60) return session['access_token'] as String;

    final res = await _http
        .post(
          Uri.parse('$url/auth/v1/token?grant_type=refresh_token'),
          headers: {'apikey': anonKey, 'Content-Type': 'application/json'},
          body: jsonEncode({'refresh_token': session['refresh_token']}),
        )
        .timeout(TripApi._timeout);

    // The app may have renewed the login, or signed out, in the meantime.
    final latest = await _read();
    if (latest['refresh_token'] != session['refresh_token']) {
      return latest['access_token'] as String;
    }
    if (res.statusCode == 200) {
      await storage.persistSession(res.body);
      onRenewed();
      return (jsonDecode(res.body) as Map)['access_token'] as String;
    }
    if (res.statusCode == 429 || res.statusCode >= 500) {
      throw ApiException(res.statusCode);
    }
    throw SignedOutException();
  }
}
