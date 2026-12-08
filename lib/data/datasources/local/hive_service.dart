import 'package:hive_flutter/hive_flutter.dart';

import '../../models/activity_record_model.dart';
import '../../models/collection_model.dart';
import '../../models/farm_model.dart';
import '../../models/outgoing_model.dart';
import '../../models/trader_model.dart';
import '../../models/trader_transaction_model.dart';

class HiveService {
  static const String farmBoxName = 'farm_box';
  static const String tradersBoxName = 'traders_box';
  static const String transactionsBoxName = 'transactions_box';
  static const String recordsBoxName = 'records_box';
  static const String collectionsBoxName = 'collections_box';
  static const String outgoingsBoxName = 'outgoings_box';
  static const String outgoingsNotesBoxName = 'outgoings_notes_box';
  static const String traderDraftsBoxName = 'trader_drafts_box';
  static const String settingsBoxName = 'settings_box';

  static Future<void> init() async {
    await Hive.initFlutter();

    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(FarmModelAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(TraderModelAdapter());
    }
    if (!Hive.isAdapterRegistered(2)) {
      Hive.registerAdapter(OperationTypeAdapter());
    }
    if (!Hive.isAdapterRegistered(3)) {
      Hive.registerAdapter(ActivityRecordModelAdapter());
    }
    if (!Hive.isAdapterRegistered(4)) {
      Hive.registerAdapter(TraderAccountEntryModelAdapter());
    }
    if (!Hive.isAdapterRegistered(5)) {
      Hive.registerAdapter(TraderTransactionModelAdapter());
    }
    if (!Hive.isAdapterRegistered(6)) {
      Hive.registerAdapter(CollectionModelAdapter());
    }
    if (!Hive.isAdapterRegistered(7)) {
      Hive.registerAdapter(OutgoingModelAdapter());
    }

    await Hive.openBox<FarmModel>(farmBoxName);
    await Hive.openBox<TraderModel>(tradersBoxName);
    await Hive.openBox<TraderTransactionModel>(transactionsBoxName);
    await Hive.openBox<ActivityRecordModel>(recordsBoxName);
    await _safeOpenBox<CollectionModel>(collectionsBoxName);
    await _safeOpenBox<OutgoingModel>(outgoingsBoxName);
    await _safeOpenBox<String>(outgoingsNotesBoxName);
    await _safeOpenBox<String>(traderDraftsBoxName);
    await _safeOpenBox<dynamic>(settingsBoxName);
  }

  static Future<void> _safeOpenBox<T>(String boxName) async {
    try {
      await Hive.openBox<T>(boxName);
    } catch (_) {
      await Hive.deleteBoxFromDisk(boxName);
      await Hive.openBox<T>(boxName);
    }
  }

  Box<FarmModel> get farmBox => Hive.box<FarmModel>(farmBoxName);
  Box<TraderModel> get tradersBox => Hive.box<TraderModel>(tradersBoxName);
  Box<TraderTransactionModel> get transactionsBox =>
      Hive.box<TraderTransactionModel>(transactionsBoxName);
  Box<ActivityRecordModel> get recordsBox =>
      Hive.box<ActivityRecordModel>(recordsBoxName);
  Box<CollectionModel> get collectionsBox =>
      Hive.box<CollectionModel>(collectionsBoxName);
  Box<OutgoingModel> get outgoingsBox =>
      Hive.box<OutgoingModel>(outgoingsBoxName);
  Box<String> get outgoingsNotesBox =>
      Hive.box<String>(outgoingsNotesBoxName);
  Box<String> get traderDraftsBox =>
      Hive.box<String>(traderDraftsBoxName);
  Box<dynamic> get settingsBox =>
      Hive.box<dynamic>(settingsBoxName);

  bool hasCompletedOnboarding() {
    return (settingsBox.get('hasCompletedOnboarding', defaultValue: false) as bool?) ?? false;
  }

  Future<void> setOnboardingCompleted() async {
    await settingsBox.put('hasCompletedOnboarding', true);
  }

  bool isDarkMode() {
    return (settingsBox.get('is_dark_mode', defaultValue: false) as bool?) ?? false;
  }

  String? getThemeId() => settingsBox.get('theme_id') as String?;

  Future<void> setThemeId(String id) async {
    await settingsBox.put('theme_id', id);
  }

  Future<void> setDarkMode(bool isDark) async {
    await settingsBox.put('is_dark_mode', isDark);
  }


  String? getTraderDraftJson(String farmId, String traderId) {
    if (farmId.isEmpty || traderId.isEmpty) return null;
    return traderDraftsBox.get('${farmId}_$traderId');
  }

  Future<void> saveTraderDraftJson(String farmId, String traderId, String jsonStr) async {
    if (farmId.isEmpty || traderId.isEmpty) return;
    await traderDraftsBox.put('${farmId}_$traderId', jsonStr);
  }

  Future<void> clearTraderDraftJson(String farmId, String traderId) async {
    if (farmId.isEmpty || traderId.isEmpty) return;
    await traderDraftsBox.delete('${farmId}_$traderId');
  }

  Future<FarmModel?> getActiveFarm() async {
    final validFarms = farmBox.values
        .where((f) => f.farmName.trim().isNotEmpty && f.ownerName.trim().isNotEmpty)
        .toList();

    if (validFarms.isEmpty) return null;

    try {
      final active = validFarms.firstWhere((f) => f.isActive == true);
      return active;
    } catch (_) {
      final first = validFarms.first;
      await setActiveFarm(first.id);
      return first;
    }
  }

  List<FarmModel> getAllFarms() {
    return farmBox.values
        .where((f) => f.farmName.trim().isNotEmpty && f.ownerName.trim().isNotEmpty)
        .toList();
  }

  Future<void> saveFarm(FarmModel farm) async {
    // Deactivate other farms if this new/updated farm is active
    if (farm.isActive == true) {
      for (final existing in farmBox.values) {
        if (existing.id != farm.id && existing.isActive == true) {
          final updated = FarmModel(
            id: existing.id,
            farmName: existing.farmName,
            ownerName: existing.ownerName,
            createdAt: existing.createdAt,
            updatedAt: existing.updatedAt,
            isActive: false,
          );
          await farmBox.put(existing.id, updated);
        }
      }
    }
    await farmBox.put(farm.id, farm);
  }

  Future<void> setActiveFarm(String farmId) async {
    for (final farm in farmBox.values) {
      final isCurrent = farm.id == farmId;
      if (farm.isActive != isCurrent) {
        final updated = FarmModel(
          id: farm.id,
          farmName: farm.farmName,
          ownerName: farm.ownerName,
          createdAt: farm.createdAt,
          updatedAt: farm.updatedAt,
          isActive: isCurrent,
        );
        await farmBox.put(farm.id, updated);
      }
    }
  }

  FarmModel? getActiveFarmSync() {
    final validFarms = farmBox.values
        .where((f) => f.farmName.trim().isNotEmpty && f.ownerName.trim().isNotEmpty)
        .toList();

    if (validFarms.isEmpty) return null;

    try {
      return validFarms.firstWhere((f) => f.isActive == true);
    } catch (_) {
      return validFarms.first;
    }
  }

  Future<void> deleteFarmAndAllData(String farmId) async {
    if (farmId.isEmpty) return;

    await farmBox.delete(farmId);

    final traderKeysToDelete = tradersBox.values
        .where((t) => t.farmId == farmId)
        .map((t) => t.id)
        .toList();
    for (final key in traderKeysToDelete) {
      await tradersBox.delete(key);
    }

    final txKeysToDelete = transactionsBox.values
        .where((tx) => tx.farmId == farmId)
        .map((tx) => tx.id)
        .toList();
    for (final key in txKeysToDelete) {
      await transactionsBox.delete(key);
    }

    final recordKeysToDelete = recordsBox.values
        .where((rec) =>
            rec.farmId == farmId ||
            (rec.transactionSnapshot?['farmId'] as String?) == farmId)
        .map((rec) => rec.id)
        .toList();
    for (final key in recordKeysToDelete) {
      await recordsBox.delete(key);
    }

    final colKeysToDelete = collectionsBox.values
        .where((c) => c.farmId == farmId)
        .map((c) => c.id)
        .toList();
    for (final key in colKeysToDelete) {
      await collectionsBox.delete(key);
    }

    final outKeysToDelete = outgoingsBox.values
        .where((o) => o.farmId == farmId)
        .map((o) => o.id)
        .toList();
    for (final key in outKeysToDelete) {
      await outgoingsBox.delete(key);
    }

    final remainingFarms = getAllFarms();
    if (remainingFarms.isNotEmpty) {
      final hasActive = remainingFarms.any((f) => f.isActive == true);
      if (!hasActive) {
        await setActiveFarm(remainingFarms.first.id);
      }
    }
  }

  List<TraderModel> getTraders({String? farmId}) {
    String? targetId = farmId;
    if (targetId == null || targetId.isEmpty) {
      final active = getActiveFarmSync();
      targetId = active?.id;
    }
    if (targetId == null || targetId.isEmpty) {
      return [];
    }
    return tradersBox.values
        .where((t) => t.farmId == targetId || t.farmId == null)
        .toList();
  }

  TraderModel? getTraderById(String id) {
    try {
      return tradersBox.values.firstWhere((element) => element.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveTrader(TraderModel trader) async {
    await tradersBox.put(trader.id, trader);
  }

  Future<void> deleteTraderAndAllData(String traderId) async {
    if (traderId.isEmpty) return;

    await tradersBox.delete(traderId);

    final txKeysToDelete = transactionsBox.values
        .where((tx) => tx.traderId == traderId)
        .map((tx) => tx.id)
        .toList();
    for (final key in txKeysToDelete) {
      await transactionsBox.delete(key);
    }

    final recordKeysToDelete = recordsBox.values
        .where((rec) {
          final recTraderId = rec.relatedTraderId;
          final snapTraderId = rec.transactionSnapshot?['traderId'] as String?;
          final snapRelTraderId = rec.transactionSnapshot?['relatedTraderId'] as String?;
          return recTraderId == traderId ||
              snapTraderId == traderId ||
              snapRelTraderId == traderId;
        })
        .map((rec) => rec.id)
        .toList();
    for (final key in recordKeysToDelete) {
      await recordsBox.delete(key);
    }
  }

  Future<void> deleteTrader(String id) async {
    await deleteTraderAndAllData(id);
  }

  List<TraderTransactionModel> getTransactions({String? farmId}) {
    String? targetId = farmId;
    if (targetId == null || targetId.isEmpty) {
      final active = getActiveFarmSync();
      targetId = active?.id;
    }
    if (targetId == null || targetId.isEmpty) {
      return [];
    }
    Iterable<TraderTransactionModel> list =
        transactionsBox.values.where((t) => t.farmId == targetId || t.farmId == null);
    final result = list.toList();
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  List<TraderTransactionModel> getTransactionsByTraderId(String traderId, {String? farmId}) {
    String? targetId = farmId;
    if (targetId == null || targetId.isEmpty) {
      final active = getActiveFarmSync();
      targetId = active?.id;
    }
    Iterable<TraderTransactionModel> list =
        transactionsBox.values.where((t) => t.traderId == traderId);
    if (targetId != null && targetId.isNotEmpty) {
      list = list.where((t) => t.farmId == targetId || t.farmId == null);
    }
    final result = list.toList();
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  Future<void> saveTransaction(TraderTransactionModel transaction) async {
    await transactionsBox.put(transaction.id, transaction);
  }

  Future<void> deleteTransaction(String id) async {
    await transactionsBox.delete(id);
  }

  List<ActivityRecordModel> getRecords() {
    final list = recordsBox.values.toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Future<void> addRecord(ActivityRecordModel record) async {
    await recordsBox.put(record.id, record);
  }

  Future<void> deleteRecord(String id) async {
    await recordsBox.delete(id);
  }

  // --- Collections Data Operations ---
  List<CollectionModel> getCollections({required String farmId}) {
    if (farmId.isEmpty) return [];
    final list = collectionsBox.values.where((c) => c.farmId == farmId).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Future<void> saveCollection(CollectionModel collection) async {
    await collectionsBox.put(collection.id, collection);
  }

  Future<void> deleteCollection(String id) async {
    await collectionsBox.delete(id);
  }

  // --- Outgoings Data Operations ---
  List<OutgoingModel> getOutgoings({required String farmId}) {
    if (farmId.isEmpty) return [];
    final list = outgoingsBox.values.where((o) => o.farmId == farmId).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Future<void> saveOutgoing(OutgoingModel outgoing) async {
    await outgoingsBox.put(outgoing.id, outgoing);
  }

  Future<void> deleteOutgoing(String id) async {
    await outgoingsBox.delete(id);
  }

  String getOutgoingsNote(String farmId) {
    if (farmId.isEmpty) return '';
    return outgoingsNotesBox.get(farmId) ?? '';
  }

  Future<void> saveOutgoingsNote(String farmId, String note) async {
    if (farmId.isEmpty) return;
    await outgoingsNotesBox.put(farmId, note);
  }

  Future<void> clearOutgoingsNote(String farmId) async {
    if (farmId.isEmpty) return;
    await outgoingsNotesBox.delete(farmId);
  }

  Future<void> clearWorkingFinancials(String farmId) async {
    if (farmId.isEmpty) return;
    final colKeys = collectionsBox.values
        .where((c) => c.farmId == farmId)
        .map((c) => c.id)
        .toList();
    for (final key in colKeys) {
      await collectionsBox.delete(key);
    }
    final outKeys = outgoingsBox.values
        .where((o) => o.farmId == farmId)
        .map((o) => o.id)
        .toList();
    for (final key in outKeys) {
      await outgoingsBox.delete(key);
    }
    await clearOutgoingsNote(farmId);
  }
}
