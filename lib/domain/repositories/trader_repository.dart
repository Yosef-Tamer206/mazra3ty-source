import '../entities/trader_entity.dart';
import '../entities/trader_transaction_entity.dart';

abstract class TraderRepository {
  Future<List<TraderEntity>> getTraders(String farmId);
  Future<TraderEntity?> getTraderById(String id);
  Future<void> addTrader(TraderEntity trader);
  Future<void> updateTrader(TraderEntity trader);
  Future<void> deleteTrader(String id);

  Future<List<TraderTransactionEntity>> getAllTransactions(String farmId);
  Future<List<TraderTransactionEntity>> getTransactionsByTraderId(String traderId, String farmId);
  Future<void> saveTransaction(
    TraderTransactionEntity transaction, {
    required String farmId,
    required String farmName,
    bool isEdit = false,
    String? previousRecordId,
    List<String>? editedFields,
    String? traderName,
  });
  Future<void> deleteTransaction(String id);

  Future<Map<String, dynamic>?> getTraderDraft(String farmId, String traderId);
  Future<void> saveTraderDraft(String farmId, String traderId, Map<String, dynamic> draftData);
  Future<void> clearTraderDraft(String farmId, String traderId);
}
