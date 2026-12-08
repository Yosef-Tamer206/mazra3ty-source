import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mazra3ty/core/routes/app_routes.dart';
import 'package:mazra3ty/domain/entities/activity_record_entity.dart';
import 'package:mazra3ty/domain/entities/app_user.dart';
import 'package:mazra3ty/domain/repositories/farm_repository.dart';
import 'package:mazra3ty/domain/repositories/financials_repository.dart';
import 'package:mazra3ty/domain/repositories/records_repository.dart';
import 'package:mazra3ty/domain/repositories/trader_repository.dart';
import 'package:mazra3ty/features/auth/cubit/auth_cubit.dart';
import 'package:mazra3ty/features/auth/cubit/auth_state.dart';
import 'package:mazra3ty/features/auth/presentation/sign_out_handler.dart';
import 'package:mazra3ty/features/financials/cubit/collections_cubit.dart';
import 'package:mazra3ty/features/financials/cubit/collections_state.dart';
import 'package:mazra3ty/features/financials/cubit/outgoings_cubit.dart';
import 'package:mazra3ty/features/financials/cubit/outgoings_state.dart';
import 'package:mazra3ty/features/home/cubit/farm_cubit.dart';
import 'package:mazra3ty/features/home/cubit/farm_state.dart';
import 'package:mazra3ty/features/records/cubit/records_cubit.dart';
import 'package:mazra3ty/features/records/cubit/records_state.dart';
import 'package:mazra3ty/features/traders/cubit/traders_cubit.dart';
import 'package:mazra3ty/features/traders/cubit/traders_state.dart';

class FakeAuth extends Cubit<AuthState> implements AuthCubit {
  FakeAuth() : super(AuthUnauthenticated());
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
  void loginAs(String id) => emit(AuthAuthenticated(
      AppUser(id: id, displayId: 1, displayName: id, email: '$id@x')));
  void logout() => emit(AuthUnauthenticated());
}

ActivityRecordEntity rec(String id, String owner) => ActivityRecordEntity(
      id: id,
      farmId: 'farm-$owner',
      farmName: 'farm-$owner',
      relatedTraderId: '',
      operationType: OperationType.enterAccounts,
      title: 'row of $owner',
      financialImpact: 1,
      createdAt: DateTime(2026, 1, 1),
    );

/// One fake for every repository the cubits take. Records come from [rows],
/// and a request can be held open with [gate] to mimic a slow network.
class Repo implements RecordsRepository, FarmRepository, TraderRepository, FinancialsRepository {
  Map<String, List<ActivityRecordEntity>> rows = {};
  Completer<void>? gate;
  @override
  Future<List<ActivityRecordEntity>> getRecords([String? farmId]) async {
    final g = gate;
    gate = null;
    if (g != null) await g.future;
    return rows[farmId] ?? [];
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  testWidgets(
      'A signs out to login at once, B signs in while A work is still pending, '
      'no A rows appear; twice in one run', (t) async {
    final auth = FakeAuth();
    final repo = Repo()
      ..rows = {
        'farm-A': [rec('a1', 'A'), rec('a2', 'A')],
        'farm-B': [rec('b1', 'B')],
      };
    final navKey = GlobalKey<NavigatorState>();
    final farm = FarmCubit(farmRepository: repo);
    final traders = TradersCubit(traderRepository: repo, farmRepository: repo);
    final records = RecordsCubit(recordsRepository: repo, farmRepository: repo);
    final collections = CollectionsCubit(
        financialsRepository: repo, farmRepository: repo, traderRepository: repo);
    final outgoings =
        OutgoingsCubit(financialsRepository: repo, farmRepository: repo);

    await t.pumpWidget(MultiBlocProvider(
      providers: [
        BlocProvider<AuthCubit>.value(value: auth),
        BlocProvider<FarmCubit>.value(value: farm),
        BlocProvider<TradersCubit>.value(value: traders),
        BlocProvider<RecordsCubit>.value(value: records),
        BlocProvider<CollectionsCubit>.value(value: collections),
        BlocProvider<OutgoingsCubit>.value(value: outgoings),
      ],
      child: SignOutHandler(
        navigatorKey: navKey,
        child: MaterialApp(
          navigatorKey: navKey,
          home: const Scaffold(body: Text('HOME')),
          onGenerateRoute: (s) => s.name == AppRoutes.login
              ? MaterialPageRoute(
                  settings: s,
                  builder: (_) => const Scaffold(body: Text('LOGIN')))
              : null,
        ),
      ),
    ));

    List<String> ids() {
      final s = records.state;
      return s is RecordsLoaded ? s.records.map((r) => r.id).toList() : [];
    }

    for (var round = 1; round <= 2; round++) {
      final reason = 'round $round';
      // A signs in and loads rows.
      auth.loginAs('A');
      await records.loadRecords('farm-A');
      expect(ids(), ['a1', 'a2'], reason: reason);

      // A has another load still running when A signs out.
      repo.gate = Completer<void>();
      final gate = repo.gate!;
      final aLoad = records.loadRecords('farm-A');
      await t.pump();

      // Sign out: login screen at once, per-user state emptied at once.
      auth.logout();
      await t.pump();
      await t.pumpAndSettle();
      expect(find.text('LOGIN'), findsOneWidget, reason: reason);
      expect(records.state, isA<RecordsInitial>(), reason: reason);
      expect(farm.state, isA<FarmInitial>());
      expect(traders.state, isA<TradersInitial>());
      expect(collections.state, isA<CollectionsInitial>());
      expect(outgoings.state, isA<OutgoingsInitial>());

      // A's background cleanup is delayed; B signs in and loads meanwhile.
      var endedSession = false;
      final aCleanupGate = Completer<void>();
      String? signedIn = 'A';
      final cleanup = AuthCubit.runSignOutCleanup(
        uidAtSignOut: 'A',
        currentUid: () => signedIn,
        unregister: aCleanupGate.future,
        endSession: () async => endedSession = true,
      );
      signedIn = 'B';
      auth.loginAs('B');
      await records.loadRecords('farm-B');
      expect(ids(), ['b1'], reason: reason);

      // Now A's delayed work finishes.
      gate.complete();
      aCleanupGate.complete();
      await aLoad;
      await cleanup;
      await t.pump();
      expect(ids(), ['b1'], reason: '$reason: A rows must not appear for B');
      expect(endedSession, isFalse,
          reason: '$reason: A cleanup must not end B session');

      // B signs out, ready for the next round.
      auth.logout();
      await t.pump();
      await t.pumpAndSettle();
      expect(find.text('LOGIN'), findsOneWidget, reason: reason);
    }
  });

  test('cleanup still ends the session when nobody signed in after', () async {
    var ended = false;
    await AuthCubit.runSignOutCleanup(
      uidAtSignOut: 'A',
      currentUid: () => 'A',
      unregister: Future.value(),
      endSession: () async => ended = true,
    );
    expect(ended, isTrue);
  });
}
