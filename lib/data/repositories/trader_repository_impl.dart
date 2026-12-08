import 'dart:convert';
import '../../domain/entities/activity_record_entity.dart';
import '../../domain/entities/trader_entity.dart';
import '../../domain/entities/trader_transaction_entity.dart';
import '../../domain/repositories/records_repository.dart';
import '../../domain/repositories/trader_repository.dart';
import '../datasources/local/hive_service.dart';
import '../datasources/remote/supabase_data_source.dart';

class TraderRepositoryImpl implements TraderRepository {
  final HiveService localDataSource;
  final SupabaseDataSource remote;
  final RecordsRepository recordsRepository;

  TraderRepositoryImpl({
    required this.localDataSource,
    required this.remote,
    required this.recordsRepository,
  });

  @override
  Future<List<TraderEntity>> getTraders(String farmId) =>
      remote.getTraders(farmId);

  @override
  Future<TraderEntity?> getTraderById(String id) => remote.getTraderById(id);

  @override
  Future<void> addTrader(TraderEntity trader) async {
    await remote.saveTrader(trader, byUserId: remote.byUserId, byName: remote.byName);
  }

  @override
  Future<void> updateTrader(TraderEntity trader) async {
    await remote.saveTrader(trader, byUserId: remote.byUserId, byName: remote.byName);
  }

  @override
  Future<void> deleteTrader(String id) async {
    await remote.deleteTrader(id);
  }

  @override
  Future<List<TraderTransactionEntity>> getAllTransactions(String farmId) =>
      remote.getTransactions(farmId);

  @override
  Future<List<TraderTransactionEntity>> getTransactionsByTraderId(
      String traderId, String farmId) async {
    final all = await getAllTransactions(farmId);
    return all.where((t) => t.traderId == traderId).toList();
  }

  @override
  Future<void> saveTransaction(
    TraderTransactionEntity transaction, {
    required String farmId,
    required String farmName,
    bool isEdit = false,
    String? previousRecordId,
    List<String>? editedFields,
    String? traderName,
  }) async {
    final targetRecordId = (previousRecordId != null && previousRecordId.isNotEmpty)
        ? previousRecordId
        : transaction.id;

    // Work out which older rows this edit replaces, but delete nothing yet:
    // the new rows are saved first, so a dropped connection can never leave the
    // user with the old data gone and the new data not saved.
    final staleRecordIds = <String>{};
    final staleTransactionIds = <String>{};
    if (isEdit || (previousRecordId != null && previousRecordId.isNotEmpty)) {
      final allRecords = await remote.getRecords(farmId);
      for (final rec in allRecords) {
        final recTxId = rec.transactionSnapshot?['transactionId'] as String?;
        final prevRecId = rec.transactionSnapshot?['previousRecordId'] as String?;

        if (rec.id == targetRecordId ||
            rec.id == previousRecordId ||
            rec.id == transaction.id ||
            (recTxId != null && recTxId == transaction.id) ||
            (recTxId != null && previousRecordId != null && recTxId == previousRecordId) ||
            (prevRecId != null && prevRecId == targetRecordId) ||
            (prevRecId != null && previousRecordId != null && prevRecId == previousRecordId) ||
            (prevRecId != null && prevRecId == transaction.id)) {
          if (recTxId != null && recTxId != transaction.id) {
            staleTransactionIds.add(recTxId);
          }
          staleRecordIds.add(rec.id);
        }
      }

      if (previousRecordId != null && previousRecordId != transaction.id) {
        staleTransactionIds.add(previousRecordId);
      }
    }

    await remote.saveTransaction(transaction, byUserId: remote.byUserId, byName: remote.byName);

    final trader = await remote.getTraderById(transaction.traderId);
    String effectiveTraderName = trader?.name ?? '';
    if (traderName != null && traderName.trim().isNotEmpty) {
      effectiveTraderName = traderName.trim();
      if (trader != null && trader.name != effectiveTraderName) {
        await remote.saveTrader(
          trader.copyWith(name: effectiveTraderName, updatedAt: DateTime.now()),
          byUserId: remote.byUserId,
          byName: remote.byName,
        );
      }
    }

    final finalEditedFields = editedFields ??
        (isEdit
            ? [
                'totalCages',
                'totalWeight',
                'cageWeight',
                'netCageWeight',
                'netWeight',
                'pricePerKg',
                'totalAmount',
                'receivedAmount',
                'remainingAmount',
                'vehicleNumber',
                if (traderName != null) 'traderName',
              ]
            : null);

    final record = ActivityRecordEntity(
      id: targetRecordId,
      farmId: farmId,
      farmName: farmName,
      relatedTraderId: transaction.traderId,
      operationType: OperationType.enterAccounts,
      title: isEdit ? 'معاملة معدلة - $effectiveTraderName' : 'معاملة جديدة - $effectiveTraderName',
      financialImpact: transaction.totalAmount,
      createdAt: DateTime.now(),
      isEdited: isEdit,
      transactionSnapshot: {
        'transactionId': transaction.id,
        'farmId': farmId,
        'farmName': farmName,
        'traderName': effectiveTraderName,
        'vehicleNumber': transaction.vehicleNumber,
        'isEdited': isEdit,
        'editedFields': finalEditedFields,
        'totalCages': transaction.totalCages,
        'totalWeight': transaction.totalWeight,
        'cageWeight': transaction.cageWeight,
        'netCageWeight': transaction.netCageWeight,
        'netWeight': transaction.netWeight,
        'pricePerKg': transaction.pricePerKg,
        'totalAmount': transaction.totalAmount,
        'receivedAmount': transaction.receivedAmount,
        'cashAmount': transaction.cashAmount,
        'walletAmount': transaction.walletAmount,
        'instapayAmount': transaction.instapayAmount,
        'remainingAmount': transaction.remainingAmount,
        'isDueToTrader': transaction.isDueToTrader,
        'entries': transaction.entries.map((e) => e.toJson()).toList(),
      },
    );

    await recordsRepository.addRecord(record);

    // The new transaction and record are saved. Only now remove the ones they
    // replace. The record that shares the new record's id was just overwritten
    // by the save above, so it is kept.
    for (final id in staleTransactionIds) {
      if (id != transaction.id) await remote.deleteTransaction(id);
    }
    for (final id in staleRecordIds) {
      if (id != targetRecordId) await remote.deleteRecord(id);
    }
    await clearTraderDraft(farmId, transaction.traderId);
  }

  @override
  Future<void> deleteTransaction(String id) => remote.deleteTransaction(id);

  // ---- Cart drafts live in Supabase (one draft per user, farm and trader).
  // Hive stays as an offline cache so a half-finished cart survives a lost
  // connection; Supabase is the source of truth across devices.

  @override
  Future<Map<String, dynamic>?> getTraderDraft(String farmId, String traderId) async {
    try {
      final row = await remote.getCartDraft(farmId: farmId, traderId: traderId);
      if (row != null) {
        final entries = (row['entries'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => {
                  'cage': e['cage']?.toString() ?? '',
                  'weight': e['weight']?.toString() ?? '',
                })
            .toList();
        final draft = {
          'vehicleNumber': (row['vehicle_number'] as String?) ?? '',
          'entries': entries,
        };
        if (entries.isNotEmpty || (draft['vehicleNumber'] as String).isNotEmpty) {
          return draft;
        }
      }
    } catch (_) {
      // Offline or backend hiccup: fall back to the local cache.
    }
    return _localDraft(farmId, traderId);
  }

  Map<String, dynamic>? _localDraft(String farmId, String traderId) {
    final jsonStr = localDataSource.getTraderDraftJson(farmId, traderId);
    if (jsonStr == null || jsonStr.trim().isEmpty) return null;
    try {
      return jsonDecode(jsonStr) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveTraderDraft(
      String farmId, String traderId, Map<String, dynamic> draftData) async {
    await localDataSource.saveTraderDraftJson(farmId, traderId, jsonEncode(draftData));
    final entries = (draftData['entries'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => {
              'cage': e['cage']?.toString() ?? '',
              'weight': e['weight']?.toString() ?? '',
            })
        .toList();
    try {
      await remote.saveCartDraft(
        farmId: farmId,
        traderId: traderId,
        vehicleNumber: (draftData['vehicleNumber'] as String?) ?? '',
        entries: entries,
      );
    } catch (_) {
      // Keep the local copy; it is pushed up on the next save.
    }
  }

  @override
  Future<void> clearTraderDraft(String farmId, String traderId) async {
    await localDataSource.clearTraderDraftJson(farmId, traderId);
    try {
      await remote.deleteCartDraft(farmId: farmId, traderId: traderId);
    } catch (_) {}
  }
}
