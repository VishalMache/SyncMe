import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

/// A problem the server expects, with a code from the SQL functions.
class RuleException implements Exception {
  final String code;
  const RuleException(this.code);
}

const _messages = {
  'not_signed_in': 'Please sign in again.',
  'invalid_name': 'Please enter a name with up to 80 characters.',
  'not_member': 'You are not a member.',
  'not_owner': 'Only the owner can do this.',
  'too_many_attempts': 'Too many attempts. Please wait a few minutes.',
  'invalid_code': 'This code is not valid.',
  'full': 'This group or room is full.',
  'room_ended': 'This room has already ended.',
  'owner_cannot_leave':
      'The owner cannot leave. Delete the group instead.',
  'not_found': 'This does not exist any more.',
  'sos_active': 'A member has an active SOS. The trip cannot end yet.',
  'invalid_transition': 'The room has changed. Please open it again.',
  'invalid_message': 'This message cannot be sent.',
  'invalid_pin': 'This pin is not valid.',
  'room_not_active': 'The trip is not running.',
};

/// Text to show to the user. Technical details never reach the screen.
String errorText(Object error) {
  if (error is RuleException) {
    return _messages[error.code] ?? 'Something went wrong.';
  }
  if (isOffline(error)) return 'No connection. Please try again.';
  return 'Something went wrong. Please try again.';
}

bool isOffline(Object error) =>
    error is SocketException ||
    error is TimeoutException ||
    error is ClientException ||
    error is AuthRetryableFetchException;

extension RpcCall on SupabaseClient {
  /// Calls a server function and turns `{"error": code}` into an exception.
  Future<Map<String, dynamic>> call(String name,
      [Map<String, dynamic> params = const {}]) async {
    final reply = Map<String, dynamic>.from(await rpc(name, params: params));
    final error = reply['error'];
    if (error != null) throw RuleException(error as String);
    return reply;
  }
}
