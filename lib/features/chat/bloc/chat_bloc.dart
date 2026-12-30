import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;
import 'package:uuid/uuid.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/services/room_channel_service.dart';
import '../../../core/utils/api_errors.dart';
import '../model/chat_message_model.dart';
import '../repository/chat_repository.dart';
import 'chat_event.dart';
import 'chat_state.dart';

export 'chat_event.dart';
export 'chat_state.dart';

class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final ChatRepository _repository;
  final RoomChannelService _channels;
  late final StreamSubscription<bool> _online;
  StreamSubscription<RoomSignal>? _signals;
  bool _flushing = false;

  String get _me => Supabase.instance.client.auth.currentUser?.id ?? '';

  ChatBloc({
    required ChatRepository chatRepository,
    required RoomChannelService channels,
    required ConnectivityService connectivity,
  })  : _repository = chatRepository,
        _channels = channels,
        super(const ChatInitial()) {
    on<ChatStarted>(_onStarted);
    on<ChatStopped>((e, emit) {
      // Another chat may already be open.
      final s = state;
      if (s is ChatActive && s.roomId != e.roomId) return;
      _signals?.cancel();
      _signals = null;
      emit(const ChatInitial());
    });
    on<ChatMessageSent>(_onSent);
    on<ChatRetryRequested>((e, emit) async {
      final s = state;
      if (s is! ChatActive) return;
      final message = s.messages.where((m) => m.id == e.messageId).firstOrNull;
      if (message?.status != MessageStatus.failed) return;
      final again = message!.copyWith(status: MessageStatus.pending);
      await _repository.queue(again);
      emit(s.merge([again]));
      add(const ChatFlushRequested());
    });
    on<ChatFlushRequested>(_onFlush);
    on<ChatSignalReceived>((e, emit) async {
      final s = state;
      if (s is! ChatActive) return;
      if (e.signal.name == 'chat_message') {
        emit(s.merge([ChatMessageModel.fromJson(e.signal.data)]));
      } else if (e.signal.name == 'connected') {
        await _loadHistory(s.roomId, emit);
      }
    });
    _online = connectivity.onConnectivityChanged
        .where((online) => online)
        .listen((_) => add(const ChatFlushRequested()));
  }

  Future<void> _onStarted(ChatStarted e, Emitter<ChatState> emit) async {
    await _signals?.cancel();
    _signals = _channels
        .watch(e.roomId)
        .listen((s) => add(ChatSignalReceived(s)));
    emit(const ChatInitial());
    await _loadHistory(e.roomId, emit, first: true);
    add(const ChatFlushRequested());
  }

  Future<void> _loadHistory(String roomId, Emitter<ChatState> emit,
      {bool first = false}) async {
    var saved = const <ChatMessageModel>[];
    try {
      saved = await _repository.getMessages(roomId);
    } catch (e) {
      debugPrint('Chat history did not load: $e');
    }
    final s = state;
    if (s is ChatActive ? s.roomId != roomId : !first) return;
    final base =
        s is ChatActive ? s : ChatActive(roomId: roomId, messages: const []);
    emit(base.merge(_repository.queued(_me, roomId: roomId)).merge(saved));
  }

  Future<void> _onSent(ChatMessageSent e, Emitter<ChatState> emit) async {
    final s = state;
    if (s is! ChatActive) return;
    final message = ChatMessageModel(
      id: const Uuid().v4(),
      roomId: s.roomId,
      senderId: _me,
      senderName: 'You', // The server fills in the real name.
      content: e.content,
      timestamp: DateTime.now(),
      status: MessageStatus.pending,
    );
    emit(s.merge([message]));
    await _repository.queue(message);
    add(const ChatFlushRequested());
  }

  Future<void> _onFlush(ChatFlushRequested e, Emitter<ChatState> emit) async {
    if (_flushing) return;
    _flushing = true;
    try {
      while (true) {
        final next = _repository
            .queued(_me)
            .where((m) => m.status == MessageStatus.pending)
            .firstOrNull;
        if (next == null) return;
        ChatMessageModel result;
        try {
          result = await _repository.send(next);
          await _repository.unqueue(next.id);
        } on RuleException {
          // Refused for good, for example after leaving the room.
          result = next.copyWith(status: MessageStatus.failed);
          await _repository.queue(result);
        }
        final s = state;
        if (s is ChatActive && s.roomId == next.roomId) {
          emit(s.merge([result]));
        }
      }
    } catch (error) {
      debugPrint('Messages stay on the phone for now: $error');
      if (!isClosed) {
        Timer(const Duration(seconds: 10), () {
          if (!isClosed) add(const ChatFlushRequested());
        });
      }
    } finally {
      _flushing = false;
    }
  }

  @override
  Future<void> close() {
    _online.cancel();
    _signals?.cancel();
    return super.close();
  }
}
