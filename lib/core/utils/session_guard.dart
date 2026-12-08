import 'package:flutter_bloc/flutter_bloc.dart';

/// Keeps one account's data from reaching the next one.
///
/// Every load or save reads [sessionGen] when it starts and emits through
/// [emitIfCurrent]. [resetSession] bumps the generation and puts the cubit back
/// to its empty state at once, so any request still running for the old account
/// is dropped when it finishes instead of showing its rows to the new account.
mixin SessionGuard<S> on Cubit<S> {
  int _sessionGen = 0;
  int get sessionGen => _sessionGen;

  void emitIfCurrent(int gen, S state) {
    if (gen != _sessionGen || isClosed) return;
    emit(state);
  }

  void resetSession(S initial) {
    _sessionGen++;
    if (!isClosed) emit(initial);
  }
}
