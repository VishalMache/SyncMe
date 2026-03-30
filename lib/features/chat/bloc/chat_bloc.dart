import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../../core/services/connectivity_service.dart';
import '../model/chat_message_model.dart';
import '../repository/chat_repository.dart';
import 'chat_event.dart';
import 'chat_state.dart';

export 'chat_event.dart';
export 'chat_state.dart';

class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final ChatRepository _chatRepository;
  final ConnectivityService _connectivityService;
  final SupabaseClient _client = Supabase.instance.client;
  
  RealtimeChannel? _channel;
  StreamSubscription? _connectivitySub;

  ChatBloc({
    required ChatRepository chatRepository,
    required ConnectivityService connectivityService,
  })  : _chatRepository = chatRepository,
        _connectivityService = connectivityService,
        super(ChatInitial()) {
    on<ChatStarted>(_onChatStarted);
    on<ChatMessageSent>(_onMessageSent);
    on<ChatMessageReceived>(_onMessageReceived);
    on<ChatOfflineFlushRequested>(_onOfflineFlushRequested);
    on<ChatStopped>(_onChatStopped);

    _connectivitySub = _connectivityService.onConnectivityChanged.listen((isConnected) {
      if (isConnected) {
        if (state is ChatActive) {
          add(const ChatOfflineFlushRequested());
        }
      }
    });
  }

  String get _currentUid => _client.auth.currentUser?.id ?? '';
  String get _currentName => _client.auth.currentUser?.userMetadata?['full_name'] ?? 'User';

  Future<void> _onChatStarted(
    ChatStarted event,
    Emitter<ChatState> emit,
  ) async {
    final roomId = event.roomId;
    
    // 1. Fetch DB history
    final dbMessages = await _chatRepository.getMessages(roomId);
    
    // 2. Fetch offline queue
    final queued = _chatRepository.getQueuedMessages(roomId);

    // Merge them and display
    final allMessages = [...dbMessages, ...queued]
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    emit(ChatActive(roomId: roomId, messages: allMessages));

    // 3. Setup Broadcast channel `room:{roomId}:chat`
    _channel?.unsubscribe();
    _channel = _client.channel('room:$roomId:chat');
    
    _channel!.onBroadcast(
        event: 'message',
        callback: (payload) {
          if (payload['sender_id'] == _currentUid) return; // ignore our own reflections
          
          final msg = ChatMessageModel.fromJson(Map<String,dynamic>.from(payload), status: MessageStatus.sent);
          add(ChatMessageReceived(msg));
        })
        .subscribe();
        
    // In case we're online at start, ensure flush exists
    if (_connectivityService.isConnected) {
      add(const ChatOfflineFlushRequested());
    }
  }

  Future<void> _onMessageSent(
    ChatMessageSent event,
    Emitter<ChatState> emit,
  ) async {
    if (state is! ChatActive) return;
    final st = state as ChatActive;

    final msgId = const Uuid().v4();
    final isOnline = _connectivityService.isConnected;

    final msg = ChatMessageModel(
      id: msgId,
      roomId: st.roomId,
      senderId: _currentUid,
      senderName: _currentName,
      content: event.content,
      timestamp: DateTime.now(),
      status: isOnline ? MessageStatus.sent : MessageStatus.pending,
    );

    // Optimistically update UI
    emit(st.copyWith(messages: List.from(st.messages)..add(msg)));

    if (isOnline) {
      // 1. Instant delivery via broadcast
      _channel?.sendBroadcastMessage(
        event: 'message',
        payload: msg.toJson(),
      );
      // 2. DB persist
      await _chatRepository.saveMessage(msg);
    } else {
      // Store in Hive queue
      await _chatRepository.queueMessage(msg);
    }
  }

  void _onMessageReceived(
    ChatMessageReceived event,
    Emitter<ChatState> emit,
  ) {
    if (state is! ChatActive) return;
    final st = state as ChatActive;
    
    if (st.messages.any((m) => m.id == event.message.id)) return;
    
    emit(st.copyWith(messages: List.from(st.messages)..add(event.message)));
  }

  Future<void> _onOfflineFlushRequested(
    ChatOfflineFlushRequested event,
    Emitter<ChatState> emit,
  ) async {
    if (state is! ChatActive) return;
    final st = state as ChatActive;

    final queued = _chatRepository.getQueuedMessages(st.roomId);
    if (queued.isEmpty) return;

    for (var msg in queued) {
      // Broadcast it
      _channel?.sendBroadcastMessage(
        event: 'message',
        payload: msg.toJson(),
      );
      // Save to DB
      await _chatRepository.saveMessage(msg);
      // Dequeue locally
      await _chatRepository.dequeueMessage(msg.id);
    }

    // Update UI states from pending -> sent
    final updatedMessages = st.messages.map((m) {
      if (queued.any((q) => q.id == m.id)) {
        return m.copyWith(status: MessageStatus.sent);
      }
      return m;
    }).toList();

    emit(st.copyWith(messages: updatedMessages));
  }

  void _onChatStopped(
    ChatStopped event,
    Emitter<ChatState> emit,
  ) {
    _channel?.unsubscribe();
    _channel = null;
    emit(ChatInitial());
  }

  @override
  Future<void> close() {
    _connectivitySub?.cancel();
    _channel?.unsubscribe();
    return super.close();
  }
}
