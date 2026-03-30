import 'package:equatable/equatable.dart';
import '../model/chat_message_model.dart';

abstract class ChatState extends Equatable {
  const ChatState();
  @override
  List<Object?> get props => [];
}

class ChatInitial extends ChatState {}

class ChatActive extends ChatState {
  final String roomId;
  final List<ChatMessageModel> messages;
  final bool isConnected;

  const ChatActive({
    required this.roomId,
    required this.messages,
    this.isConnected = true,
  });

  ChatActive copyWith({
    String? roomId,
    List<ChatMessageModel>? messages,
    bool? isConnected,
  }) {
    return ChatActive(
      roomId: roomId ?? this.roomId,
      messages: messages ?? this.messages,
      isConnected: isConnected ?? this.isConnected,
    );
  }

  @override
  List<Object?> get props => [roomId, messages, isConnected];
}
