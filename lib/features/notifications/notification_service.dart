import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Phone push (Firebase Cloud Messaging, free). Everything here is best effort:
/// if Firebase or the permission is not available the in-app list still works.
class NotificationService {
  NotificationService._();

  static bool _ready = false;
  static String? _token;
  static StreamSubscription<AuthState>? _authSub;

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
      FirebaseMessaging.instance.onTokenRefresh.listen((t) {
        _token = t;
        _register();
      });
      _authSub?.cancel();
      _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((e) {
        // Sign-in only: a silent token refresh must not re-run the permission setup.
        if (e.session != null &&
            (e.event == AuthChangeEvent.signedIn ||
                e.event == AuthChangeEvent.initialSession)) {
          _setup();
        }
      });
      if (Supabase.instance.client.auth.currentSession != null) _setup();
    } catch (e) {
      debugPrint('push init failed: $e');
    }
  }

  static Future<void> _setup() async {
    if (!_ready) return;
    try {
      await FirebaseMessaging.instance.requestPermission();
      _token = await FirebaseMessaging.instance.getToken();
      await _register();
    } catch (e) {
      debugPrint('push setup failed: $e');
    }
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
      debugPrint('push register failed: $e');
    }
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
