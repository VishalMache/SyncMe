import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/hive_service.dart';
import '../model/chat_message_model.dart';

class ChatRepository {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<ChatMessageModel>> getMessages(String roomId) async {
    try {
      final response = await _client
          .from('room_messages')
          .select()
          .eq('room_id', roomId)
          .order('created_at', ascending: true)
          .limit(100);
          
      return response.map((json) => ChatMessageModel.fromJson(json)).toList();
    } catch (_) {
      // Fallback if table doesn't exist yet or connection fails
      return [];
    }
  }

  Future<void> saveMessage(ChatMessageModel message) async {
    try {
      await _client.from('room_messages').insert(message.toJson());
    } catch (e) {
      // Best effort background insert
    }
  }

  Future<void> queueMessage(ChatMessageModel message) async {
    final queue = _getQueue();
    queue.add(message.toJson());
    await HiveService.chatQueue.put('queue', queue);
  }

  Future<void> dequeueMessage(String messageId) async {
    final queue = _getQueue();
    queue.removeWhere((item) => item['id'] == messageId);
    await HiveService.chatQueue.put('queue', queue);
  }

  List<ChatMessageModel> getQueuedMessages(String roomId) {
    final queue = _getQueue();
    return queue
        .where((item) => item['room_id'] == roomId)
        .map((json) => ChatMessageModel.fromJson(Map<String, dynamic>.from(json), status: MessageStatus.pending))
        .toList();
  }

  List<Map<String, dynamic>> _getQueue() {
    final raw = HiveService.chatQueue.get('queue', defaultValue: <dynamic>[]);
    return List<Map<String, dynamic>>.from(raw.map((e) => Map<String, dynamic>.from(e)));
  }
}
