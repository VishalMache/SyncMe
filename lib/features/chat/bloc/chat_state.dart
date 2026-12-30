import 'package:equatable/equatable.dart';
import '../model/chat_message_model.dart';

abstract class ChatState extends Equatable {
  const ChatState();
  @override
  List<Object?> get props => [];
}

class ChatInitial extends ChatState {
  const ChatInitial();
}

class ChatActive extends ChatState {
  final String roomId;

  /// Oldest first.
  final List<ChatMessageModel> messages;

  const ChatActive({required this.roomId, required this.messages});

  /// Adds or replaces messages by id and keeps them in time order.
  ChatActive merge(Iterable<ChatMessageModel> changed) {
    final byId = {for (final m in messages) m.id: m};
    for (final m in changed) {
      // A confirmed message never goes back to waiting.
      if (byId[m.id]?.status == MessageStatus.sent &&
          m.status != MessageStatus.sent) {
        continue;
      }
      byId[m.id] = m;
    }
    return ChatActive(
      roomId: roomId,
      messages: byId.values.toList()
        ..sort((a, b) => a.timestamp.compareTo(b.timestamp)),
    );
  }

  @override
  List<Object?> get props => [roomId, messages];
}
