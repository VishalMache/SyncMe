import '../../../core/services/room_channel_service.dart';

sealed class ChatEvent {
  const ChatEvent();
}

class ChatStarted extends ChatEvent {
  final String roomId;
  const ChatStarted(this.roomId);
}

class ChatStopped extends ChatEvent {
  final String roomId;
  const ChatStopped(this.roomId);
}

class ChatMessageSent extends ChatEvent {
  final String content;
  const ChatMessageSent(this.content);
}

/// The user tapped a message that could not be sent.
class ChatRetryRequested extends ChatEvent {
  final String messageId;
  const ChatRetryRequested(this.messageId);
}

/// Send everything that is still waiting on this phone.
class ChatFlushRequested extends ChatEvent {
  const ChatFlushRequested();
}

class ChatSignalReceived extends ChatEvent {
  final RoomSignal signal;
  const ChatSignalReceived(this.signal);
}
