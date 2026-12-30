import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;
import '../model/user_model.dart';
import '../repository/auth_repository.dart';
import '../../../core/utils/api_errors.dart';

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

class AccountDeleteRequested extends AuthEvent {
  const AccountDeleteRequested();
}

/// Supabase reported a completed sign-in, or a login that is no longer valid.
class _SessionChanged extends AuthEvent {
  final bool signedIn;
  const _SessionChanged(this.signedIn);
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

  /// Something that went wrong while staying signed in.
  final String? problem;
  const AuthAuthenticated(this.user, {this.problem});
  @override
  List<Object?> get props => [user, problem];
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
  final AuthRepository _repository;

  /// Stops sharing and unregisters this phone while the login still works.
  final Future<void> Function() _beforeSignOut;

  /// Removes personal data from this phone.
  final Future<void> Function() _afterSignOut;
  late final StreamSubscription<supa.AuthState> _sub;

  AuthBloc({
    required AuthRepository authRepository,
    required Future<void> Function() beforeSignOut,
    required Future<void> Function() afterSignOut,
  })  : _repository = authRepository,
        _beforeSignOut = beforeSignOut,
        _afterSignOut = afterSignOut,
        super(const AuthInitial()) {
    on<AuthStarted>((e, emit) => _enter(emit));
    on<GoogleSignInRequested>((e, emit) async {
      emit(const AuthLoading());
      try {
        await _repository.signInWithGoogle();
        // The user may close the browser, so the button must work again.
        emit(const AuthUnauthenticated());
      } catch (error) {
        debugPrint('Sign-in did not open: $error');
        emit(AuthError(errorText(error)));
      }
    });
    on<SignOutRequested>((e, emit) async {
      emit(const AuthLoading());
      await _beforeSignOut();
      await _repository.signOut();
      await _leave(emit);
    });
    on<AccountDeleteRequested>((e, emit) async {
      final before = state;
      if (before is! AuthAuthenticated) return;
      try {
        await _repository.deleteAccount();
      } catch (error) {
        debugPrint('Account was not deleted: $error');
        emit(AuthAuthenticated(before.user,
            problem:
                'Your account was not deleted. Please check your connection and try again.'));
        emit(before);
        return;
      }
      emit(const AuthLoading());
      await _beforeSignOut();
      await _repository.signOut();
      await _repository.deleteSavedRoutes();
      await _leave(emit);
    });
    on<_SessionChanged>((e, emit) async {
      if (e.signedIn) {
        await _enter(emit);
      } else if (state is AuthAuthenticated) {
        await _leave(emit);
      }
    });

    _sub = supa.Supabase.instance.client.auth.onAuthStateChange.listen(
      (data) {
        // A renewed token changes nothing for the app.
        if (data.event == supa.AuthChangeEvent.signedIn) {
          add(const _SessionChanged(true));
        } else if (data.event == supa.AuthChangeEvent.signedOut) {
          add(const _SessionChanged(false));
        }
      },
      // For example a renewal without connection. The login itself stays.
      onError: (Object error) => debugPrint('Auth: $error'),
    );
  }

  Future<void> _enter(Emitter<AuthState> emit) async {
    if (state is! AuthAuthenticated) emit(const AuthLoading());
    try {
      final user = await _repository.getCurrentUser();
      emit(user == null ? const AuthUnauthenticated() : AuthAuthenticated(user));
    } catch (error) {
      debugPrint('Profile did not load: $error');
      // Someone who is already signed in stays signed in.
      if (state is AuthAuthenticated) return;
      emit(AuthError(errorText(error)));
    }
  }

  Future<void> _leave(Emitter<AuthState> emit) async {
    await _afterSignOut();
    emit(const AuthUnauthenticated());
  }

  @override
  Future<void> close() {
    _sub.cancel();
    return super.close();
  }
}
