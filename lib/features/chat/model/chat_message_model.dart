import 'package:equatable/equatable.dart';

enum MessageStatus { pending, sent, failed }

class ChatMessageModel extends Equatable {
  final String id;
  final String roomId;
  final String senderId;
  final String senderName;
  final String content;
  final DateTime timestamp;
  final MessageStatus status;

  const ChatMessageModel({
    required this.id,
    required this.roomId,
    required this.senderId,
    required this.senderName,
    required this.content,
    required this.timestamp,
    this.status = MessageStatus.sent,
  });

  factory ChatMessageModel.fromJson(Map<String, dynamic> json, {MessageStatus status = MessageStatus.sent}) {
    return ChatMessageModel(
      id: json['id'] as String,
      roomId: json['room_id'] as String,
      senderId: json['sender_id'] as String,
      senderName: switch (json['sender_name']) {
        final String name when name.trim().isNotEmpty => name,
        _ => 'Member',
      },
      content: json['content'] as String,
      timestamp: DateTime.parse(json['created_at'] as String).toLocal(),
      status: status,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'room_id': roomId,
      'sender_id': senderId,
      'sender_name': senderName,
      'content': content,
      'created_at': timestamp.toUtc().toIso8601String(),
    };
  }

  ChatMessageModel copyWith({
    String? id,
    String? roomId,
    String? senderId,
    String? senderName,
    String? content,
    DateTime? timestamp,
    MessageStatus? status,
  }) {
    return ChatMessageModel(
      id: id ?? this.id,
      roomId: roomId ?? this.roomId,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      content: content ?? this.content,
      timestamp: timestamp ?? this.timestamp,
      status: status ?? this.status,
    );
  }

  @override
  List<Object?> get props => [id, roomId, senderId, senderName, content, timestamp, status];
}
