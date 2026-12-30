import 'dart:async';
import 'dart:io';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/utils/api_errors.dart';
import '../../auth/model/user_model.dart';
import '../../auth/repository/auth_repository.dart';

// ── Events ───────────────────────────────────────────────────────────────────

abstract class ProfileEvent extends Equatable {
  const ProfileEvent();
  @override
  List<Object?> get props => [];
}

class ProfileLoadRequested extends ProfileEvent {
  const ProfileLoadRequested();
}

/// The user signed out.
class ProfileCleared extends ProfileEvent {
  const ProfileCleared();
}

class ProfileUpdateRequested extends ProfileEvent {
  final String displayName;

  /// Null clears the value.
  final String? phone;
  final String? bio;

  const ProfileUpdateRequested({
    required this.displayName,
    required this.phone,
    required this.bio,
  });

  @override
  List<Object?> get props => [displayName, phone, bio];
}

class ProfileAvatarUploadRequested extends ProfileEvent {
  final File imageFile;
  const ProfileAvatarUploadRequested(this.imageFile);
  @override
  List<Object?> get props => [imageFile];
}

// ── States ───────────────────────────────────────────────────────────────────

abstract class ProfileState extends Equatable {
  const ProfileState();
  @override
  List<Object?> get props => [];
}

class ProfileInitial extends ProfileState {
  const ProfileInitial();
}

class ProfileLoading extends ProfileState {
  const ProfileLoading();
}

class ProfileLoaded extends ProfileState {
  final UserModel user;
  const ProfileLoaded(this.user);
  @override
  List<Object?> get props => [user];
}

class ProfileUpdating extends ProfileState {
  final UserModel user; // keep showing current data while updating
  const ProfileUpdating(this.user);
  @override
  List<Object?> get props => [user];
}

class ProfileUpdateSuccess extends ProfileState {
  final UserModel user;
  const ProfileUpdateSuccess(this.user);
  @override
  List<Object?> get props => [user];
}

class ProfileError extends ProfileState {
  final String message;
  final UserModel? user; // keep existing data if available
  const ProfileError(this.message, {this.user});
  @override
  List<Object?> get props => [message, user];
}

// ── Bloc ─────────────────────────────────────────────────────────────────────

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  final AuthRepository _authRepository;

  ProfileBloc({required AuthRepository authRepository})
      : _authRepository = authRepository,
        super(const ProfileInitial()) {
    on<ProfileLoadRequested>(_onProfileLoadRequested);
    on<ProfileCleared>((e, emit) => emit(const ProfileInitial()));
    on<ProfileUpdateRequested>(_onProfileUpdateRequested);
    on<ProfileAvatarUploadRequested>(_onProfileAvatarUploadRequested);
  }

  // ── Handlers ─────────────────────────────────────────────────────────────

  Future<void> _onProfileLoadRequested(
    ProfileLoadRequested event,
    Emitter<ProfileState> emit,
  ) async {
    if (_currentUser == null) emit(const ProfileLoading());
    try {
      debugPrint('🔄 PROFILE: loading current user...');
      final user = await _authRepository.getCurrentUser();
      if (user != null) {
        emit(ProfileLoaded(user));
      } else {
        emit(const ProfileError('User not found'));
      }
    } catch (e) {
      debugPrint('❌ PROFILE: load failed → $e');
      emit(ProfileError(errorText(e)));
    }
  }

  Future<void> _onProfileUpdateRequested(
    ProfileUpdateRequested event,
    Emitter<ProfileState> emit,
  ) async {
    final currentUser = _currentUser;
    if (currentUser == null) return;

    emit(ProfileUpdating(currentUser));
    try {
      debugPrint('🔄 PROFILE: updating...');
      final updated = await _authRepository.updateProfile(
        displayName: event.displayName,
        phone: event.phone,
        bio: event.bio,
      );
      debugPrint('✅ PROFILE: updated → ${updated.displayName}');
      emit(ProfileUpdateSuccess(updated));
      // Settle back to loaded after brief success state
      await Future.delayed(const Duration(milliseconds: 300));
      emit(ProfileLoaded(updated));
    } catch (e) {
      debugPrint('❌ PROFILE: update failed → $e');
      emit(ProfileError(errorText(e), user: currentUser));
      await Future.delayed(const Duration(milliseconds: 300));
      emit(ProfileLoaded(currentUser));
    }
  }

  Future<void> _onProfileAvatarUploadRequested(
    ProfileAvatarUploadRequested event,
    Emitter<ProfileState> emit,
  ) async {
    final currentUser = _currentUser;
    if (currentUser == null) return;

    emit(ProfileUpdating(currentUser));
    try {
      debugPrint('🔄 PROFILE: uploading avatar...');
      final updated = await _authRepository.uploadAvatar(event.imageFile);
      emit(ProfileUpdateSuccess(updated));
      await Future.delayed(const Duration(milliseconds: 300));
      emit(ProfileLoaded(updated));
    } catch (e) {
      debugPrint('❌ PROFILE: avatar upload failed → $e');
      emit(ProfileError(errorText(e), user: currentUser));
      await Future.delayed(const Duration(milliseconds: 300));
      emit(ProfileLoaded(currentUser));
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  UserModel? get _currentUser {
    final s = state;
    if (s is ProfileLoaded) return s.user;
    if (s is ProfileUpdating) return s.user;
    if (s is ProfileUpdateSuccess) return s.user;
    if (s is ProfileError) return s.user;
    return null;
  }
}
