import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mazra3ty/data/datasources/local/hive_service.dart';
import 'package:mazra3ty/data/datasources/remote/supabase_data_source.dart';
import 'package:mazra3ty/data/repositories/trader_repository_impl.dart';
import 'package:mazra3ty/domain/entities/activity_record_entity.dart';
import 'package:mazra3ty/domain/entities/trader_entity.dart';
import 'package:mazra3ty/domain/entities/trader_transaction_entity.dart';
import 'package:mazra3ty/domain/repositories/records_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FakeRemote implements SupabaseDataSource {
  final log = <String>[];
  bool dropOnSaveTransaction = false;
  bool dropOnAddRecord = false;
  @override
  String get byUserId => 'u';
  @override
  String get byName => 'n';
  @override
  Future<List<ActivityRecordEntity>> getRecords(String farmId) async => [
        ActivityRecordEntity(
          id: 'rec-old',
          farmId: farmId,
          farmName: 'f',
          relatedTraderId: 't1',
          operationType: OperationType.enterAccounts,
          title: 'old',
          financialImpact: 1,
          createdAt: DateTime(2026, 1, 1),
          transactionSnapshot: {'transactionId': 'tx-old'},
        ),
        ActivityRecordEntity(
          id: 'rec-other',
          farmId: farmId,
          farmName: 'f',
          relatedTraderId: 't2',
          operationType: OperationType.enterAccounts,
          title: 'unrelated',
          financialImpact: 1,
          createdAt: DateTime(2026, 1, 1),
          transactionSnapshot: {'transactionId': 'tx-other'},
        ),
      ];
  @override
  Future<void> saveTransaction(TraderTransactionEntity t,
      {required String byUserId, required String byName}) async {
    if (dropOnSaveTransaction) throw Exception('network dropped');
    log.add('saveTransaction ${t.id}');
  }

  @override
  Future<TraderEntity?> getTraderById(String id) async => null;
  @override
  Future<void> deleteTransaction(String id) async => log.add('deleteTransaction $id');
  @override
  Future<void> deleteRecord(String id) async => log.add('deleteRecord $id');
  @override
  Future<void> deleteCartDraft(
          {required String farmId, required String traderId}) async =>
      log.add('deleteDraft');
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FakeRecords implements RecordsRepository {
  final FakeRemote remote;
  FakeRecords(this.remote);
  @override
  Future<void> addRecord(ActivityRecordEntity record) async {
    if (remote.dropOnAddRecord) throw Exception('network dropped');
    remote.log.add('addRecord ${record.id}');
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FakeHive implements HiveService {
  @override
  Future<void> clearTraderDraftJson(String farmId, String traderId) async {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

TraderTransactionEntity tx(String id) => TraderTransactionEntity(
      id: id,
      traderId: 't1',
      farmId: 'farm',
      vehicleNumber: 'v',
      entries: const [],
      totalCages: 1,
      totalWeight: 1,
      cageWeight: 1,
      netCageWeight: 1,
      netWeight: 1,
      pricePerKg: 1,
      totalAmount: 1,
      receivedAmount: 1,
      remainingAmount: 0,
      isDueToTrader: false,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 2),
    );

TraderRepositoryImpl repo(FakeRemote r) => TraderRepositoryImpl(
    localDataSource: FakeHive(), remote: r, recordsRepository: FakeRecords(r));

void main() {
  group('editing a transaction never deletes before the new rows are saved', () {
    test('connection drops while saving the new transaction: nothing deleted',
        () async {
      final r = FakeRemote()..dropOnSaveTransaction = true;
      await expectLater(
        repo(r).saveTransaction(tx('tx-new'),
            farmId: 'farm', farmName: 'f', isEdit: true, previousRecordId: 'rec-old'),
        throwsException,
      );
      expect(r.log.where((e) => e.startsWith('delete')), isEmpty);
    });

    test('connection drops while saving the record: old rows still there',
        () async {
      final r = FakeRemote()..dropOnAddRecord = true;
      await expectLater(
        repo(r).saveTransaction(tx('tx-new'),
            farmId: 'farm', farmName: 'f', isEdit: true, previousRecordId: 'rec-old'),
        throwsException,
      );
      expect(r.log.where((e) => e.startsWith('delete')), isEmpty);
    });

    test('normal edit: saves first, then removes only the replaced rows',
        () async {
      final r = FakeRemote();
      await repo(r).saveTransaction(tx('tx-new'),
          farmId: 'farm', farmName: 'f', isEdit: true, previousRecordId: 'rec-old');
      final firstDelete = r.log.indexWhere((e) => e.startsWith('delete') && e != 'deleteDraft');
      expect(r.log.indexOf('saveTransaction tx-new'), lessThan(firstDelete));
      expect(r.log.indexOf('addRecord rec-old'), lessThan(firstDelete));
      expect(r.log, contains('deleteTransaction tx-old'));
      expect(r.log, isNot(contains('deleteRecord rec-old'))); // overwritten by the new one
      expect(r.log.any((e) => e.contains('other')), isFalse);
    });

    test('a plain add deletes nothing', () async {
      final r = FakeRemote();
      await repo(r).saveTransaction(tx('tx-add'), farmId: 'farm', farmName: 'f');
      expect(r.log.where((e) => e.startsWith('delete') && e != 'deleteDraft'), isEmpty);
    });
  });

  test('lists are read in pages: 2500 rows are all returned', () async {
    final requests = <String>[];
    final mock = MockClient((req) async {
      requests.add(req.url.query);
      final offset = int.parse(req.url.queryParameters['offset'] ?? '0');
      final limit = int.parse(req.url.queryParameters['limit'] ?? '1000');
      final rows = [
        for (var i = offset; i < 2500 && i < offset + limit; i++)
          {
            'id': 'r$i',
            'farm_id': 'farm',
            'operation_type': 'enterAccounts',
            'created_at': '2026-01-01T00:00:00+00:00',
          }
      ];
      return http.Response(jsonEncode(rows), 200, request: req,
          headers: {'content-type': 'application/json'});
    });
    final client = SupabaseClient('http://localhost:1', 'anon', httpClient: mock);
    final ds = SupabaseDataSource(client);
    final records = await ds.getRecords('farm');
    expect(records.length, 2500);
    expect(records.map((e) => e.id).toSet().length, 2500);
    expect(requests.length, 3);
  });
}
