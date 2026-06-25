import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../model/room_model.dart';
import '../model/room_member_model.dart';
import '../repository/room_repository.dart';

// ── Events ────────────────────────────────────────────────────────────────────

abstract class RoomEvent extends Equatable {
  const RoomEvent();
  @override
  List<Object?> get props => [];
}

class RoomCreateRequested extends RoomEvent {
  final String groupId;
  final String name;
  final String? description;
  final bool startImmediately;
  const RoomCreateRequested({
    required this.groupId,
    required this.name,
    this.description,
    this.startImmediately = false,
  });
  @override
  List<Object?> get props => [groupId, name, description, startImmediately];
}

class RoomLoadRequested extends RoomEvent {
  final String roomId;
  const RoomLoadRequested(this.roomId);
  @override
  List<Object?> get props => [roomId];
}

class RoomJoinByCodeRequested extends RoomEvent {
  final String roomCode;
  const RoomJoinByCodeRequested(this.roomCode);
  @override
  List<Object?> get props => [roomCode];
}

class RoomStartRequested extends RoomEvent {
  final String roomId;
  const RoomStartRequested(this.roomId);
  @override
  List<Object?> get props => [roomId];
}

class RoomEndRequested extends RoomEvent {
  final String roomId;
  const RoomEndRequested(this.roomId);
  @override
  List<Object?> get props => [roomId];
}

class RoomLeaveRequested extends RoomEvent {
  final String roomId;
  const RoomLeaveRequested(this.roomId);
  @override
  List<Object?> get props => [roomId];
}

class RoomDeleteRequested extends RoomEvent {
  final String roomId;
  final String groupId;
  const RoomDeleteRequested({required this.roomId, required this.groupId});
  @override
  List<Object?> get props => [roomId, groupId];
}

class RoomSubscribeRequested extends RoomEvent {
  final String roomId;
  const RoomSubscribeRequested(this.roomId);
  @override
  List<Object?> get props => [roomId];
}

class RoomUnsubscribeRequested extends RoomEvent {
  const RoomUnsubscribeRequested();
}

class GroupRoomsLoadRequested extends RoomEvent {
  final String groupId;
  const GroupRoomsLoadRequested(this.groupId);
  @override
  List<Object?> get props => [groupId];
}

class MyRecentRoomsLoadRequested extends RoomEvent {
  const MyRecentRoomsLoadRequested();
}

// Internal events from realtime
class _RoomUpdated extends RoomEvent {
  final RoomModel room;
  const _RoomUpdated(this.room);
}

class _RoomMembersUpdated extends RoomEvent {
  final List<RoomMemberModel> members;
  const _RoomMembersUpdated(this.members);
}

// ── States ────────────────────────────────────────────────────────────────────

abstract class RoomState extends Equatable {
  const RoomState();
  @override
  List<Object?> get props => [];
}

class RoomInitial extends RoomState {
  const RoomInitial();
}

class RoomLoading extends RoomState {
  const RoomLoading();
}

class RoomCreated extends RoomState {
  final RoomModel room;
  const RoomCreated(this.room);
  @override
  List<Object?> get props => [room];
}

class RoomLoaded extends RoomState {
  final RoomModel room;
  final List<RoomMemberModel> members;
  const RoomLoaded({required this.room, this.members = const []});
  @override
  List<Object?> get props => [room, members];
}

class RoomJoined extends RoomState {
  final RoomModel room;
  const RoomJoined(this.room);
  @override
  List<Object?> get props => [room];
}

class GroupRoomsLoaded extends RoomState {
  final List<RoomModel> rooms;
  const GroupRoomsLoaded(this.rooms);
  @override
  List<Object?> get props => [rooms];
}

class MyRecentRoomsLoaded extends RoomState {
  final List<RoomModel> rooms;
  const MyRecentRoomsLoaded(this.rooms);
  @override
  List<Object?> get props => [rooms];
}

class RoomEnded extends RoomState {
  final RoomModel room;
  const RoomEnded(this.room);
  @override
  List<Object?> get props => [room];
}

class RoomLeftState extends RoomState {
  final String roomId;
  const RoomLeftState(this.roomId);
  @override
  List<Object?> get props => [roomId];
}

class RoomError extends RoomState {
  final String message;
  const RoomError(this.message);
  @override
  List<Object?> get props => [message];
}

// ── Bloc ──────────────────────────────────────────────────────────────────────

class RoomBloc extends Bloc<RoomEvent, RoomState> {
  final RoomRepository _roomRepository;
  RealtimeChannel? _channel;

  RoomBloc({required RoomRepository roomRepository})
      : _roomRepository = roomRepository,
        super(const RoomInitial()) {
    on<RoomCreateRequested>(_onRoomCreateRequested);
    on<RoomLoadRequested>(_onRoomLoadRequested);
    on<RoomJoinByCodeRequested>(_onRoomJoinByCodeRequested);
    on<RoomStartRequested>(_onRoomStartRequested);
    on<RoomEndRequested>(_onRoomEndRequested);
    on<RoomLeaveRequested>(_onRoomLeaveRequested);
    on<RoomSubscribeRequested>(_onRoomSubscribeRequested);
    on<RoomUnsubscribeRequested>(_onRoomUnsubscribeRequested);
    on<GroupRoomsLoadRequested>(_onGroupRoomsLoadRequested);
    on<MyRecentRoomsLoadRequested>(_onMyRecentRoomsLoadRequested);
    on<_RoomUpdated>(_onRoomUpdated);
    on<_RoomMembersUpdated>(_onRoomMembersUpdated);
    on<RoomDeleteRequested>(_onRoomDeleteRequested);
  }

  Future<void> _onRoomCreateRequested(
    RoomCreateRequested event,
    Emitter<RoomState> emit,
  ) async {
    emit(const RoomLoading());
    try {
      final room = await _roomRepository.createRoom(
        groupId: event.groupId,
        name: event.name,
        description: event.description,
        startImmediately: event.startImmediately,
      );
      emit(RoomCreated(room));
    } catch (e) {
      debugPrint('❌ ROOM: create failed → $e');
      emit(RoomError(e.toString()));
    }
  }

  Future<void> _onRoomLoadRequested(
    RoomLoadRequested event,
    Emitter<RoomState> emit,
  ) async {
    emit(const RoomLoading());
    try {
      final room = await _roomRepository.getRoom(event.roomId);
      final members = await _roomRepository.getRoomMembers(event.roomId);
      emit(RoomLoaded(room: room, members: members));
    } catch (e) {
      debugPrint('❌ ROOM: load failed → $e');
      emit(RoomError(e.toString()));
    }
  }

  Future<void> _onRoomJoinByCodeRequested(
    RoomJoinByCodeRequested event,
    Emitter<RoomState> emit,
  ) async {
    emit(const RoomLoading());
    try {
      final room = await _roomRepository.joinRoomByCode(event.roomCode);
      emit(RoomJoined(room));
    } catch (e) {
      debugPrint('❌ ROOM: join failed → $e');
      emit(RoomError(e.toString()));
    }
  }

  Future<void> _onRoomStartRequested(
    RoomStartRequested event,
    Emitter<RoomState> emit,
  ) async {
    try {
      final room = await _roomRepository.startRoom(event.roomId);
      final members = await _roomRepository.getRoomMembers(event.roomId);
      emit(RoomLoaded(room: room, members: members));
    } catch (e) {
      emit(RoomError(e.toString()));
    }
  }

  Future<void> _onRoomEndRequested(
    RoomEndRequested event,
    Emitter<RoomState> emit,
  ) async {
    try {
      final room = await _roomRepository.endRoom(event.roomId);
      emit(RoomEnded(room));
    } catch (e) {
      emit(RoomError(e.toString()));
    }
  }

  Future<void> _onRoomLeaveRequested(
    RoomLeaveRequested event,
    Emitter<RoomState> emit,
  ) async {
    try {
      await _roomRepository.leaveRoom(event.roomId);
      emit(RoomLeftState(event.roomId));
    } catch (e) {
      emit(RoomError(e.toString()));
    }
  }

  Future<void> _onRoomSubscribeRequested(
    RoomSubscribeRequested event,
    Emitter<RoomState> emit,
  ) async {
    _channel = _roomRepository.subscribeToRoom(
      roomId: event.roomId,
      onRoomUpdate: (room) => add(_RoomUpdated(room)),
      onMembersUpdate: (members) => add(_RoomMembersUpdated(members)),
    );
    debugPrint('✅ ROOM: subscribed to ${event.roomId}');
  }

  Future<void> _onRoomUnsubscribeRequested(
    RoomUnsubscribeRequested event,
    Emitter<RoomState> emit,
  ) async {
    if (_channel != null) {
      _roomRepository.unsubscribe(_channel!);
      _channel = null;
    }
  }

  Future<void> _onGroupRoomsLoadRequested(
    GroupRoomsLoadRequested event,
    Emitter<RoomState> emit,
  ) async {
    try {
      final rooms = await _roomRepository.getGroupRooms(event.groupId);
      emit(GroupRoomsLoaded(rooms));
    } catch (e) {
      emit(RoomError(e.toString()));
    }
  }

  void _onRoomUpdated(_RoomUpdated event, Emitter<RoomState> emit) {
    if (state is RoomLoaded) {
      final current = state as RoomLoaded;
      if (event.room.status == 'ended') {
        emit(RoomEnded(event.room));
        return;
      }
      emit(RoomLoaded(room: event.room, members: current.members));
    }
  }

  void _onRoomMembersUpdated(
      _RoomMembersUpdated event, Emitter<RoomState> emit) {
    if (state is RoomLoaded) {
      final current = state as RoomLoaded;
      emit(RoomLoaded(room: current.room, members: event.members));
    }
  }

  Future<void> _onRoomDeleteRequested(
    RoomDeleteRequested event,
    Emitter<RoomState> emit,
  ) async {
    try {
      await _roomRepository.deleteRoom(event.roomId);
      final rooms = await _roomRepository.getGroupRooms(event.groupId);
      emit(GroupRoomsLoaded(rooms));
    } catch (e) {
      emit(RoomError(e.toString()));
    }
  }

  Future<void> _onMyRecentRoomsLoadRequested(
    MyRecentRoomsLoadRequested event,
    Emitter<RoomState> emit,
  ) async {
    try {
      final rooms = await _roomRepository.getMyRecentRooms();
      emit(MyRecentRoomsLoaded(rooms));
    } catch (e) {
      debugPrint('❌ ROOM: my recent rooms failed → $e');
      emit(MyRecentRoomsLoaded(const []));
    }
  }

  @override
  Future<void> close() {
    if (_channel != null) {
      _roomRepository.unsubscribe(_channel!);
    }
    return super.close();
  }
}