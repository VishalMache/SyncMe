import 'package:equatable/equatable.dart';
import '../model/chat_message_model.dart';

abstract class ChatEvent extends Equatable {
  const ChatEvent();
  @override
  List<Object?> get props => [];
}

class ChatStarted extends ChatEvent {
  final String roomId;
  const ChatStarted(this.roomId);
  @override
  List<Object?> get props => [roomId];
}

class ChatMessageSent extends ChatEvent {
  final String content;
  const ChatMessageSent(this.content);
  @override
  List<Object?> get props => [content];
}

class ChatMessageReceived extends ChatEvent {
  final ChatMessageModel message;
  const ChatMessageReceived(this.message);
  @override
  List<Object?> get props => [message];
}

class ChatOfflineFlushRequested extends ChatEvent {
  const ChatOfflineFlushRequested();
}

class ChatStopped extends ChatEvent {
  const ChatStopped();
}
