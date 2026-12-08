import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/utils/session_guard.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/id_generator.dart';
import '../../../domain/entities/trader_entity.dart';
import '../../../domain/entities/trader_transaction_entity.dart';
import '../../../domain/repositories/farm_repository.dart';
import '../../../domain/repositories/trader_repository.dart';
import 'traders_state.dart';
import '../../../core/utils/error_messages.dart';

class TradersCubit extends Cubit<TradersState> with SessionGuard<TradersState> {
  final TraderRepository traderRepository;
  final FarmRepository farmRepository;

  TradersCubit({
    required this.traderRepository,
    required this.farmRepository,
  }) : super(TradersInitial());

  Future<void> loadTraders([String? farmId, bool silent = false]) async {
    final g = sessionGen;
    if (!silent || state is! TradersLoaded) emitIfCurrent(g, TradersLoading());
    try {
      String fId = farmId ?? '';
      if (fId.isEmpty) {
        final activeFarm = await farmRepository.getActiveFarm();
        fId = activeFarm?.id ?? '';
      }

      if (fId.isEmpty) {
        emitIfCurrent(g, TradersEmpty());
        return;
      }

      final traders = await traderRepository.getTraders(fId);
      final transactions = await traderRepository.getAllTransactions(fId);

      if (traders.isEmpty) {
        emitIfCurrent(g, TradersEmpty());
        return;
      }

      final activeTraderIds = traders.map((t) => t.id).toSet();
      final activeTransactions = transactions.where((tx) =>
          activeTraderIds.contains(tx.traderId) &&
          (tx.farmId == fId || tx.farmId.isEmpty)).toList();

      double totalCalculated = 0.0;
      double totalReceived = 0.0;
      double totalRemaining = 0.0;
      double totalDue = 0.0;
      double totalNetWeight = 0.0;

      for (final tx in activeTransactions) {
        totalCalculated += tx.totalAmount;
        totalReceived += tx.receivedAmount;
        totalNetWeight += tx.netWeight;
        final diff = tx.totalAmount - tx.receivedAmount;
        if (diff > 0) {
          totalRemaining += diff;
        } else if (diff < 0) {
          totalDue += (tx.receivedAmount - tx.totalAmount);
        }
      }

      emitIfCurrent(g, TradersLoaded(
        traders: traders,
        allTransactions: transactions,
        totalCalculatedAmount: totalCalculated,
        totalReceivedAmount: totalReceived,
        totalRemainingAmount: totalRemaining,
        totalDueAmount: totalDue,
        totalNetWeight: totalNetWeight,
      ));
    } catch (e) {
      // A failed quiet refresh keeps the list already on screen.
      if (silent && state is TradersLoaded) return;
      emitIfCurrent(g, TradersError(message: friendlyErrorMessage(e)));
    }
  }

  Future<void> addTrader({
    required String farmId,
    required String name,
    required String vehicleNumber,
  }) async {
    final g = sessionGen;
    if (name.trim().isEmpty) {
      emitIfCurrent(g, TradersError(message: AppStrings.traderNameRequired));
      return;
    }

    emitIfCurrent(g, TradersLoading());
    try {
      final now = DateTime.now();
      final trader = TraderEntity(
        id: newId(),
        farmId: farmId,
        name: name.trim(),
        vehicleNumber: vehicleNumber.trim(),
        createdAt: now,
        updatedAt: now,
      );

      await traderRepository.addTrader(trader);
      await loadTraders(farmId);
    } catch (e) {
      emitIfCurrent(g, TradersError(message: friendlyErrorMessage(e)));
    }
  }

  Future<void> deleteTrader(String id, String farmId) async {
    final g = sessionGen;
    emitIfCurrent(g, TradersLoading());
    try {
      await traderRepository.deleteTrader(id);
      await loadTraders(farmId);
    } catch (e) {
      emitIfCurrent(g, TradersError(message: friendlyErrorMessage(e)));
    }
  }

  Future<void> saveTransaction(
    TraderTransactionEntity transaction, {
    required String farmId,
    required String farmName,
    bool isEdit = false,
    String? previousRecordId,
    List<String>? editedFields,
    String? traderName,
  }) async {
    final g = sessionGen;
    emitIfCurrent(g, TradersLoading());
    try {
      await traderRepository.saveTransaction(
        transaction,
        farmId: farmId,
        farmName: farmName,
        isEdit: isEdit,
        previousRecordId: previousRecordId,
        editedFields: editedFields,
        traderName: traderName,
      );
      await loadTraders(farmId);
    } catch (e) {
      emitIfCurrent(g, TradersError(message: friendlyErrorMessage(e)));
    }
  }

  Future<Map<String, dynamic>?> loadTraderDraft(String farmId, String traderId) async {
    try {
      return await traderRepository.getTraderDraft(farmId, traderId);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveTraderDraft(
      String farmId, String traderId, Map<String, dynamic> draftData) async {
    try {
      await traderRepository.saveTraderDraft(farmId, traderId, draftData);
    } catch (_) {}
  }

  Future<void> clearTraderDraft(String farmId, String traderId) async {
    try {
      await traderRepository.clearTraderDraft(farmId, traderId);
    } catch (_) {}
  }
}
