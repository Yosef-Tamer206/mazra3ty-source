import 'package:flutter/foundation.dart';

/// The bottom tabs live inside MainShellScreen, but a voice command can be
/// spoken from any of them. This is the one-way channel: whoever understands
/// "افتح التحصيل" asks for a tab, the shell switches to it.
class ShellTabs {
  ShellTabs._();

  static const int home = 0;
  static const int outgoings = 1;
  static const int collections = 2;
  static const int history = 3;
  static const int profile = 4;

  /// Null means "no pending request".
  static final ValueNotifier<int?> request = ValueNotifier<int?>(null);

  static void open(int index) {
    request.value = index;
  }

  static void consume() {
    request.value = null;
  }
}
