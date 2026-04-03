import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../model/user_model.dart';
import '../repository/auth_repository.dart';
import '../../../core/services/fcm_service.dart';

// ── Events ───────────────────────────────────────────────────────────────────

abstract class AuthEvent extends Equatable {
  const AuthEvent();
  @override
  List<Object?> get props => [];
}

class AuthStarted extends AuthEvent {
  const AuthStarted();
}

class GoogleSignInRequested extends AuthEvent {
  const GoogleSignInRequested();
}

class SignOutRequested extends AuthEvent {
  const SignOutRequested();
}

class FcmTokenUpdateRequested extends AuthEvent {
  final String token;
  const FcmTokenUpdateRequested(this.token);
  @override
  List<Object?> get props => [token];
}

class _AuthStateChanged extends AuthEvent {
  final Session? session;
  const _AuthStateChanged(this.session);
  @override
  List<Object?> get props => [session];
}

// ── States ───────────────────────────────────────────────────────────────────

abstract class AuthState extends Equatable {
  const AuthState();
  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {
  const AuthInitial();
}

class AuthLoading extends AuthState {
  const AuthLoading();
}

class AuthAuthenticated extends AuthState {
  final UserModel user;
  const AuthAuthenticated(this.user);
  @override
  List<Object?> get props => [user];
}

class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated();
}

class AuthError extends AuthState {
  final String message;
  const AuthError(this.message);
  @override
  List<Object?> get props => [message];
}

// ── Bloc ─────────────────────────────────────────────────────────────────────

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _authRepository;
  StreamSubscription? _supabaseAuthSub;

  AuthBloc({required AuthRepository authRepository})
      : _authRepository = authRepository,
        super(const AuthInitial()) {
    on<AuthStarted>(_onAuthStarted);
    on<GoogleSignInRequested>(_onGoogleSignInRequested);
    on<SignOutRequested>(_onSignOutRequested);
    on<FcmTokenUpdateRequested>(_onFcmTokenUpdateRequested);
    on<_AuthStateChanged>(_onAuthStateChanged);

    _listenToSupabaseAuthChanges();
  }

  // ── Handlers ─────────────────────────────────────────────────────────────

  Future<void> _onAuthStarted(
    AuthStarted event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      debugPrint('🔄 AUTH: checking existing session...');
      final user = await _authRepository.getCurrentUser();
      if (user != null) {
        debugPrint('✅ AUTH: existing session found → ${user.email}');
        emit(AuthAuthenticated(user));
        _initFcm();
      } else {
        debugPrint('ℹ️ AUTH: no existing session');
        emit(const AuthUnauthenticated());
      }
    } catch (e) {
      debugPrint('❌ AUTH: session check failed → $e');
      emit(const AuthUnauthenticated());
    }
  }

  Future<void> _onGoogleSignInRequested(
    GoogleSignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      debugPrint('🔄 AUTH: opening Google sign-in browser...');
      await _authRepository.signInWithGoogle();
      // Completion handled by _AuthStateChanged via onAuthStateChange
    } catch (e) {
      debugPrint('❌ AUTH: Google sign-in error → $e');
      emit(AuthError(e.toString()));
    }
  }

  Future<void> _onSignOutRequested(
    SignOutRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      await _authRepository.signOut();
      emit(const AuthUnauthenticated());
    } catch (e) {
      emit(AuthError(e.toString()));
    }
  }

  Future<void> _onFcmTokenUpdateRequested(
    FcmTokenUpdateRequested event,
    Emitter<AuthState> emit,
  ) async {
    try {
      await _authRepository.updateFcmToken(event.token);
    } catch (_) {
      // Non-fatal
    }
  }

  Future<void> _onAuthStateChanged(
    _AuthStateChanged event,
    Emitter<AuthState> emit,
  ) async {
    debugPrint('🔄 AUTH: _onAuthStateChanged triggered — session exists: ${event.session != null}');

    if (event.session == null) {
      debugPrint('ℹ️ AUTH: session null — emitting Unauthenticated');
      emit(const AuthUnauthenticated());
      return;
    }

    // Trigger profile/user load on sign-in, refreshment, or update
    try {
      debugPrint('🔄 AUTH: completeSignIn() starting...');
      final user = await _authRepository.completeSignIn();
      debugPrint('✅ AUTH: completeSignIn() success → ${user.email}');
      
      // Always emit to ensure state is fresh (handles userUpdated too)
      emit(AuthAuthenticated(user));
      _initFcm();
    } catch (e, stack) {
      debugPrint('❌ AUTH: completeSignIn() FAILED → $e');
      debugPrint('❌ STACK: $stack');
      emit(AuthError(e.toString()));
    }
  }

  // ── FCM ───────────────────────────────────────────────────────────────────

  void _initFcm() async {
    try {
      final token = await FcmService.requestPermissionAndGetToken();
      if (token != null) {
        add(FcmTokenUpdateRequested(token));
      }
    } catch (_) {
      // Non-fatal
    }
  }

  // ── Supabase auth stream ──────────────────────────────────────────────────

  void _listenToSupabaseAuthChanges() {
    _supabaseAuthSub = Supabase.instance.client.auth.onAuthStateChange.listen(
      (data) {
        final event = data.event;
        debugPrint('📡 AUTH_SUB: Received change event → $event');

        if (event == AuthChangeEvent.signedIn) {
          add(_AuthStateChanged(data.session));
        } else if (event == AuthChangeEvent.signedOut) {
          add(_AuthStateChanged(null));
        } else if (event == AuthChangeEvent.tokenRefreshed) {
          // Only update if not already authenticated (avoiding double-poll)
          if (state is! AuthAuthenticated) {
            add(_AuthStateChanged(data.session));
          }
        } else if (event == AuthChangeEvent.userUpdated) {
          // Handle profile updates (display name, etc.)
          add(_AuthStateChanged(data.session));
        }
      },
    );
  }

  @override
  Future<void> close() {
    _supabaseAuthSub?.cancel();
    return super.close();
  }
}