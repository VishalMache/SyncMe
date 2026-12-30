import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/hive_service.dart';
import '../../../core/utils/api_errors.dart';
import '../model/chat_message_model.dart';

class ChatRepository {
  final SupabaseClient _client = Supabase.instance.client;

  /// The newest 100 messages, oldest first.
  Future<List<ChatMessageModel>> getMessages(String roomId) async {
    final rows = await _client
        .from('room_messages')
        .select()
        .eq('room_id', roomId)
        .order('created_at', ascending: false)
        .limit(100);
    return rows.reversed.map(ChatMessageModel.fromJson).toList();
  }

  /// Saves the message on the server. Repeating it is harmless.
  Future<ChatMessageModel> send(ChatMessageModel message) async {
    final reply = await _client.call('send_message', {
      'p_id': message.id,
      'p_room_id': message.roomId,
      'p_content': message.content,
      'p_sent_at': message.timestamp.toUtc().toIso8601String(),
    });
    _client.functions
        .invoke('notify-chat', body: {'message_id': message.id})
        .then<void>((_) {}, onError: (Object e) {
      debugPrint('Chat notification was not sent: $e');
    });
    return ChatMessageModel.fromJson(reply['message'] as Map<String, dynamic>);
  }

  // Messages stay on the phone until the server has them. One entry per
  // message, so two writes at the same time cannot lose one.

  Future<void> queue(ChatMessageModel message) =>
      HiveService.chatQueue.put(message.id, {
        ...message.toJson(),
        'failed': message.status == MessageStatus.failed,
      });

  Future<void> unqueue(String messageId) =>
      HiveService.chatQueue.delete(messageId);

  /// Unsent messages of [userId], in all rooms or in [roomId], oldest first.
  List<ChatMessageModel> queued(String userId, {String? roomId}) =>
      HiveService.chatQueue.values
          .whereType<Map>()
          .map((raw) => ChatMessageModel.fromJson(
                Map<String, dynamic>.from(raw),
                status: raw['failed'] == true
                    ? MessageStatus.failed
                    : MessageStatus.pending,
              ))
          .where((m) =>
              m.senderId == userId && (roomId == null || m.roomId == roomId))
          .toList()
        ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
}
