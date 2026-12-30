import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;
import '../model/room_model.dart';
import '../model/room_member_model.dart';
import '../repository/room_repository.dart';
import '../../../core/services/room_channel_service.dart';
import '../../../core/utils/api_errors.dart';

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

/// For group members who are not in the room yet, or who left it.
class RoomJoinRequested extends RoomEvent {
  final String roomId;
  const RoomJoinRequested(this.roomId);
  @override
  List<Object?> get props => [roomId];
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

class _RoomSignalled extends RoomEvent {
  final RoomSignal signal;
  const _RoomSignalled(this.signal);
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

  bool isMember(String userId) => members.any((m) => m.userId == userId);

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

/// The lobby and the map each have their own instance for one room. One more
/// instance serves the lists, creating, and joining.
class RoomBloc extends Bloc<RoomEvent, RoomState> {
  final RoomRepository _rooms;
  final RoomChannelService _channels;
  StreamSubscription<RoomSignal>? _signals;

  RoomBloc({
    required RoomRepository roomRepository,
    required RoomChannelService channels,
  })  : _rooms = roomRepository,
        _channels = channels,
        super(const RoomInitial()) {
    on<RoomLoadRequested>((e, emit) async {
      if (state is! RoomLoaded) emit(const RoomLoading());
      await _try(emit, () => _load(e.roomId, emit));
    });
    on<RoomCreateRequested>((e, emit) async {
      emit(const RoomLoading());
      await _try(emit, () async {
        emit(RoomCreated(await _rooms.createRoom(
          groupId: e.groupId,
          name: e.name,
          description: e.description,
          startImmediately: e.startImmediately,
        )));
      });
    });
    on<RoomJoinByCodeRequested>((e, emit) async {
      emit(const RoomLoading());
      await _try(emit,
          () async => emit(RoomJoined(await _rooms.joinRoomByCode(e.roomCode))));
    });
    on<RoomJoinRequested>((e, emit) => _try(emit, () async {
          await _rooms.joinRoom(e.roomId);
          await _load(e.roomId, emit);
        }));
    on<RoomStartRequested>((e, emit) => _try(emit, () async {
          await _rooms.startRoom(e.roomId);
          await _load(e.roomId, emit);
        }));
    on<RoomEndRequested>((e, emit) => _try(emit,
        () async => emit(RoomEnded(await _rooms.endRoom(e.roomId)))));
    on<RoomLeaveRequested>((e, emit) => _try(emit, () async {
          await _rooms.leaveRoom(e.roomId);
          await _signals?.cancel();
          emit(RoomLeftState(e.roomId));
        }));
    on<RoomDeleteRequested>((e, emit) async {
      await _try(emit, () => _rooms.deleteRoom(e.roomId));
      add(GroupRoomsLoadRequested(e.groupId));
    });
    on<GroupRoomsLoadRequested>((e, emit) => _try(
        emit,
        () async =>
            emit(GroupRoomsLoaded(await _rooms.getGroupRooms(e.groupId)))));
    on<MyRecentRoomsLoadRequested>((e, emit) async {
      try {
        emit(MyRecentRoomsLoaded(await _rooms.getMyRecentRooms()));
      } catch (error) {
        // Offline: the screen keeps the rooms it already shows.
        debugPrint('Recent rooms did not load: $error');
      }
    });
    on<_RoomSignalled>(_onSignal);
  }

  /// Shows a problem without losing the room that is on screen.
  Future<void> _try(
      Emitter<RoomState> emit, Future<void> Function() work) async {
    final before = state;
    try {
      await work();
    } catch (error) {
      debugPrint('Room action failed: $error');
      emit(RoomError(errorText(error)));
      if (before is RoomLoaded) emit(before);
    }
  }

  Future<void> _load(String roomId, Emitter<RoomState> emit) async {
    final before = state;
    final room = await _rooms.getRoom(roomId);
    final loaded =
        RoomLoaded(room: room, members: await _rooms.getRoomMembers(roomId));
    if (room.status == RoomStatus.ended &&
        before is RoomLoaded &&
        before.room.status != RoomStatus.ended) {
      emit(RoomEnded(room));
      return;
    }
    emit(loaded);
    final me = Supabase.instance.client.auth.currentUser?.id ?? '';
    if (loaded.isMember(me) && room.status != RoomStatus.ended) {
      _signals ??=
          _channels.watch(roomId).listen((s) => add(_RoomSignalled(s)));
    }
  }

  Future<void> _onSignal(_RoomSignalled e, Emitter<RoomState> emit) async {
    final current = state;
    if (current is! RoomLoaded) return;
    switch (e.signal.name) {
      case 'connected' || 'room_changed' || 'members_changed':
        try {
          await _load(current.room.id, emit);
        } catch (error) {
          if (!isOffline(error)) emit(RoomError(errorText(error)));
        }
    }
  }

  @override
  Future<void> close() {
    _signals?.cancel();
    return super.close();
  }
}
