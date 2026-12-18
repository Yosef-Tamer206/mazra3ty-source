import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../auth/cubit/auth_cubit.dart';
import '../../core/di/injection_container.dart' as di;
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Phone push (Firebase Cloud Messaging, free). Everything here is best effort:
/// if Firebase or the permission is not available the in-app list still works.
class NotificationService {
  NotificationService._();

  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  static String? lastError;
  static bool _errorShown = false;
  static bool _ready = false;
  static String? _token;
  static StreamSubscription<AuthState>? _authSub;
  static RealtimeChannel? _accessChannel;

  static Future<void> init() async {
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: 'AIzaSyCpIKN7LVLHMRnWDmPbhkaJPXpy9sz5Q_c',
          appId: '1:508001719742:android:afe112bd90445d1b2d95ef',
          messagingSenderId: '508001719742',
          projectId: 'mazra3ty-app',
        ),
      );
      _ready = true;
      // A push that lands while the app is open draws no system notification,
      // so show it in-app instead of dropping it silently.
      FirebaseMessaging.onMessage.listen((m) {
        final n = m.notification;
        final text = [
          if (n?.title != null) n!.title!,
          if (n?.body != null) n!.body!,
        ].join('\n');
        if (text.isEmpty) return;
        messengerKey.currentState?.showSnackBar(
          SnackBar(content: Text(text), duration: const Duration(seconds: 6)),
        );
      });
      FirebaseMessaging.instance.onTokenRefresh.listen((t) {
        _token = t;
        _register();
      });
      _authSub?.cancel();
      _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((e) {
        // Sign-in only. A cold start is covered by the direct call below, so
        // reacting to initialSession as well used to start a second setup at
        // the same moment as the first.
        if (e.session != null && e.event == AuthChangeEvent.signedIn) {
          _setup();
        }
      });
      if (Supabase.instance.client.auth.currentSession != null) _setup();
    } catch (e) {
      _fail('init', e);
    }
  }

  /// One setup at a time. Two permission requests at once make Firebase throw
  /// "A request for permissions is already running"; that used to be reported
  /// to the user as «الإشعارات مش شغالة» and, worse, skipped the token.
  static Future<void>? _setupInFlight;
  static bool _deniedShown = false;

  static Future<void> _setup() {
    final running = _setupInFlight;
    if (running != null) return running;
    final future = _runSetup();
    _setupInFlight = future;
    return future.whenComplete(() {
      if (identical(_setupInFlight, future)) _setupInFlight = null;
    });
  }

  static Future<void> _runSetup() async {
    if (!_ready) return;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        // Genuinely refused in the phone's settings: a calm line, not an error.
        _notifyDenied();
        return;
      }
      _token = await FirebaseMessaging.instance.getToken();
      await _register();
      await _watchAccess();
    } catch (_) {
      // Transient (no network, a request still settling): retry once quietly
      // before anything is said to the user.
      try {
        await Future<void>.delayed(const Duration(seconds: 2));
        _token = await FirebaseMessaging.instance.getToken();
        await _register();
        await _watchAccess();
      } catch (e2) {
        _fail('setup', e2);
      }
    }
  }

  static void _notifyDenied() {
    if (_deniedShown) return;
    _deniedShown = true;
    Future<void>.delayed(const Duration(seconds: 3), () {
      messengerKey.currentState?.showSnackBar(
        const SnackBar(
          content: Text('الإشعارات مقفولة من إعدادات التليفون.'),
          duration: Duration(seconds: 6),
        ),
      );
    });
  }

  static Future<void> _register() async {
    final t = _token;
    if (t == null || Supabase.instance.client.auth.currentSession == null) {
      return;
    }
    try {
      await Supabase.instance.client
          .rpc('register_device_token', params: {'p_token': t});
    } catch (e) {
      _fail('register', e);
    }
  }

  /// Signs the phone out the moment this account is suspended, blocked or
  /// removed, instead of waiting for the next cold start.
  static Future<void> _watchAccess() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await _accessChannel?.unsubscribe();
      _accessChannel = client
          .channel('access-watch-$uid')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'account_access',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: uid,
            ),
            callback: (_) => _checkAccess(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'blocked_users',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: uid,
            ),
            callback: (_) => _checkAccess(),
          )
          .subscribe();
    } catch (e) {
      debugPrint('access watch failed: $e');
    }
  }

  static Future<void> _checkAccess() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    var revoked = false;
    try {
      final blocked = await client
          .from('blocked_users')
          .select('user_id')
          .eq('user_id', uid)
          .limit(1);
      revoked = (blocked as List).isNotEmpty;
      if (!revoked) {
        final row = await client
            .from('account_access')
            .select('status')
            .eq('user_id', uid)
            .maybeSingle();
        final status = (row?['status'] as String?) ?? 'approved';
        revoked = status != 'approved';
      }
    } catch (_) {
      return;
    }
    if (!revoked) return;
    await unregister();
    await di.sl<AuthCubit>().signOut();
    messengerKey.currentState?.showSnackBar(
      const SnackBar(content: Text('تم إيقاف حسابك.')),
    );
  }

  /// Records the failure and shows it once, so a broken push setup is never
  /// silent in a release build.
  static void _fail(String where, Object e) {
    lastError = '$where: $e';
    debugPrint('push $where failed: $e');
    if (_errorShown) return;
    _errorShown = true;
    Future<void>.delayed(const Duration(seconds: 3), () {
      messengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Text('الإشعارات مش شغالة: $lastError'),
          duration: const Duration(seconds: 8),
        ),
      );
    });
  }

  /// Call before signing out so this phone stops getting the old user's pushes.
  static Future<void> unregister() async {
    final t = _token;
    if (t == null) return;
    try {
      await Supabase.instance.client
          .rpc('unregister_device_token', params: {'p_token': t});
    } catch (_) {}
  }
}
