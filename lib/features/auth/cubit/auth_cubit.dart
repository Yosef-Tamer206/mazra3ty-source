import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'package:flutter_bloc/flutter_bloc.dart';
import '../../notifications/notification_service.dart';
import '../../../core/constants/app_strings.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import '../../../data/datasources/remote/supabase_data_source.dart';
import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  final SupabaseClient client;
  final SupabaseDataSource dataSource;

  /// Why the last sign-in/sign-up was turned away: 'pending' or 'blocked'.
  String? lastDenial;

  StreamSubscription<dynamic>? _sessionSub;

  AuthCubit({required this.client, required this.dataSource})
      : super(AuthInitial()) {
    // If the server ends the session while the app is open (expired or revoked),
    // go back to the login screen instead of staying on empty screens.
    _sessionSub = client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedOut && state is AuthAuthenticated) {
        dataSource.currentAppUser = null;
        emit(AuthUnauthenticated());
      }
    });
  }

  @override
  Future<void> close() {
    _sessionSub?.cancel();
    return super.close();
  }

  Future<void> checkSession() async {
    emit(AuthLoading());
    if (client.auth.currentSession == null) {
      emit(AuthUnauthenticated());
      return;
    }
    // A saved session is valid even when the phone is offline at start. Try a
    // few times before giving up, so a weak signal does not look like a logout.
    // The session itself is never touched here.
    const waits = [Duration(seconds: 1), Duration(seconds: 2)];
    for (var attempt = 0;; attempt++) {
      try {
        await refreshUser();
        return;
      } catch (_) {
        if (attempt >= waits.length) {
          emit(AuthUnauthenticated());
          return;
        }
        await Future<void>.delayed(waits[attempt]);
      }
    }
  }

  Future<void> refreshUser() async {
    final user = await dataSource.getCurrentAppUser();
    dataSource.currentAppUser = user;
    if (user == null) {
      emit(AuthUnauthenticated());
      return;
    }
    // Access is decided by the admin: blocked and not-yet-approved accounts can
    // sign in but are thrown straight back out.
    final accessStatus = await dataSource.currentAccountStatus();
    lastDenial = null;
    if (accessStatus == 'pending') {
      lastDenial = 'pending';
      await client.auth.signOut();
      dataSource.currentAppUser = null;
      emit(AuthUnauthenticated());
      return;
    }
    if (accessStatus == 'blocked' || await dataSource.isCurrentUserBlocked()) {
      lastDenial = 'blocked';
      await client.auth.signOut();
      dataSource.currentAppUser = null;
      emit(AuthUnauthenticated());
      return;
    }
    emit(AuthAuthenticated(user));
  }

  Future<String?> signIn({required String email, required String password}) async {
    emit(AuthLoading());
    try {
      await client.auth.signInWithPassword(email: email.trim(), password: password);
      await refreshUser();
      if (state is! AuthAuthenticated) {
        return lastDenial == 'pending' ? AppStrings.accountPending : AppStrings.accountBlocked;
      }
      return null;
    } on AuthException catch (e) {
      emit(AuthUnauthenticated());
      return _friendlyAuthError(e);
    } catch (e) {
      emit(AuthUnauthenticated());
      return AppStrings.unexpectedError;
    }
  }

  Future<String?> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    emit(AuthLoading());
    try {
      final res = await client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'display_name': displayName.trim()},
      );
      if (res.user == null) {
        emit(AuthUnauthenticated());
        return AppStrings.couldNotCreateAccount;
      }
      await refreshUser();
      if (state is! AuthAuthenticated && lastDenial == 'pending') {
        return AppStrings.accountPending;
      }
      return null;
    } on AuthException catch (e) {
      emit(AuthUnauthenticated());
      return _friendlyAuthError(e);
    } catch (e) {
      emit(AuthUnauthenticated());
      return AppStrings.unexpectedError;
    }
  }

  /// Sends the recovery email. Its link opens the app through the
  /// com.yosef.mazra3ty2://reset scheme and lands on the new-password screen.
  Future<String?> sendPasswordResetLink(String email) async {
    try {
      await client.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: 'com.yosef.mazra3ty2://reset',
      );
      return null;
    } on AuthException catch (e) {
      return _friendlyAuthError(e);
    } catch (e) {
      return AppStrings.unexpectedError;
    }
  }

  Future<void> signOut() async {
    // Leave immediately: clear the local user and show the login screen first.
    // The push-token removal and the session end then run in the background,
    // so nothing waits on the network. The token call starts before the session
    // is ended so it still goes out with the old account's session.
    final uidAtSignOut = client.auth.currentUser?.id;
    dataSource.currentAppUser = null;
    final unregister =
        NotificationService.unregister().timeout(const Duration(seconds: 3));
    emit(AuthUnauthenticated());
    unawaited(runSignOutCleanup(
      uidAtSignOut: uidAtSignOut,
      currentUid: () => client.auth.currentUser?.id,
      unregister: unregister,
      endSession: () => client.auth
          .signOut(scope: SignOutScope.local)
          .timeout(const Duration(seconds: 5)),
    ));
  }

  /// Background part of signing out. It only ends the session that was open
  /// when the user tapped sign out: if another account has signed in while this
  /// was waiting (slow network), that new session is left alone.
  @visibleForTesting
  static Future<void> runSignOutCleanup({
    required String? uidAtSignOut,
    required String? Function() currentUid,
    required Future<void> unregister,
    required Future<void> Function() endSession,
  }) async {
    try {
      await unregister;
    } catch (_) {}
    final now = currentUid();
    if (now != null && now != uidAtSignOut) return; // a new account is signed in
    try {
      await endSession();
    } catch (_) {}
  }

  String _friendlyAuthError(AuthException e) {
    final msg = e.message.toLowerCase();
    // Wrong credentials must never be reported as a weak password: a user with
    // a perfectly good password gets told it is too short and never learns the
    // real reason. Match the specific phrases, not the word "password".
    if (msg.contains('invalid login') || msg.contains('invalid email or password')) {
      return AppStrings.invalidCredentials;
    }
    if (msg.contains('already registered') || msg.contains('already been registered')) {
      return AppStrings.emailAlreadyRegistered;
    }
    if (msg.contains('not confirmed')) return AppStrings.emailNotConfirmed;
    if (msg.contains('password should be') ||
        msg.contains('password is too weak') ||
        msg.contains('weak password')) {
      return AppStrings.passwordWeak;
    }
    if (msg.contains('email')) return AppStrings.invalidEmail;
    return e.message;
  }
}
