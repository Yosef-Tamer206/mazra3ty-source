import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/utils/session_guard.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/id_generator.dart';
import '../../../domain/entities/collection_entity.dart';
import '../../../domain/repositories/farm_repository.dart';
import '../../../domain/repositories/financials_repository.dart';
import '../../../domain/repositories/trader_repository.dart';
import 'collections_state.dart';
import '../../../core/utils/error_messages.dart';

class CollectionsCubit extends Cubit<CollectionsState> with SessionGuard<CollectionsState> {
  final FinancialsRepository financialsRepository;
  final FarmRepository farmRepository;
  final TraderRepository traderRepository;

  CollectionsCubit({
    required this.financialsRepository,
    required this.farmRepository,
    required this.traderRepository,
  }) : super(CollectionsInitial());

  Future<void> loadCollections([String? farmId, bool silent = false]) async {
    final g = sessionGen;
    if (!silent) emitIfCurrent(g, CollectionsLoading());
    try {
      String fId = farmId ?? '';
      if (fId.isEmpty) {
        final activeFarm = await farmRepository.getActiveFarm();
        fId = activeFarm?.id ?? '';
      }

      if (fId.isEmpty) {
        emitIfCurrent(g, const CollectionsLoaded(
          collections: [],
          totalCollections: 0.0,
          traderRemainingMap: {},
        ));
        return;
      }

      final collections = await financialsRepository.getCollections(fId);
      final traders = await traderRepository.getTraders(fId);
      final transactions = await traderRepository.getAllTransactions(fId);

      // الواصل = المبلغ + الباقي. The remaining is money received too (cash,
      // wallet or InstaPay), and every row in the summary already prints
      // amount + remaining, so the total has to include it or it contradicts
      // its own rows. Non-cash remainings still produce their automatic
      // outgoing, which then cancels them out in the net exactly once.
      double total = 0.0;
      for (final col in collections) {
        total += (col.amount + col.remaining).truncateToDouble();
      }

      final Map<String, double> remainingMap = {};
      for (final col in collections) {
        final normName = col.traderName.trim().toLowerCase();
        if (!remainingMap.containsKey(normName)) {
          if (col.remaining != 0.0) {
            remainingMap[normName] = col.remaining.truncateToDouble();
          } else {
            final matchingTrader = traders.where(
              (t) => col.traderId.isNotEmpty
                  ? t.id == col.traderId
                  : t.name.trim().toLowerCase() == normName,
            ).firstOrNull;

            if (matchingTrader != null) {
              double remaining = 0.0;
              final traderTxs = transactions.where((tx) => tx.traderId == matchingTrader.id);
              for (final tx in traderTxs) {
                final diff = tx.totalAmount - tx.receivedAmount;
                if (diff > 0) remaining += diff.truncateToDouble();
              }
              remainingMap[normName] = remaining;
            } else {
              remainingMap[normName] = 0.0;
            }
          }
        }
      }

      emitIfCurrent(g, CollectionsLoaded(
        collections: collections,
        totalCollections: total.truncateToDouble(),
        traderRemainingMap: remainingMap,
      ));
    } catch (e) {
      emitIfCurrent(g, CollectionsError(message: friendlyErrorMessage(e)));
    }
  }

  Future<bool> saveCollection({
    String? id,
    required String farmId,
    required String traderName,
    required double amount,
    double? remaining,
    String? remainingPaymentMethod,
  }) async {
    final g = sessionGen;
    if (traderName.trim().isEmpty) {
      emitIfCurrent(g, CollectionsError(message: AppStrings.traderNameRequired));
      return false;
    }

    try {
      final now = DateTime.now();
      double finalRemaining = remaining?.truncateToDouble() ?? 0.0;
      String finalMethod = remainingPaymentMethod ?? AppStrings.cashAmount;

      CollectionEntity? existing;
      if (id != null) {
        final existingCollections = await financialsRepository.getCollections(farmId);
        existing = existingCollections.where((c) => c.id == id).firstOrNull;
        if (existing != null && remaining == null) {
          finalRemaining = existing.remaining;
        }
      }

      // Link to the trader by id when the typed name matches exactly one trader of this farm.
      String linkedTraderId = '';
      final typed = traderName.trim().toLowerCase();
      final farmTraders = await traderRepository.getTraders(farmId);
      final matches = farmTraders.where((t) => t.name.trim().toLowerCase() == typed).toList();
      if (matches.length == 1) linkedTraderId = matches.first.id;

      final collection = CollectionEntity(
        id: id ?? newId(),
        farmId: farmId,
        traderName: traderName.trim(),
        traderId: linkedTraderId,
        amount: amount.truncateToDouble(),
        remaining: finalRemaining,
        remainingPaymentMethod: finalMethod,
        // Editing keeps the original date and the original creator.
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
        createdBy: existing?.createdBy ?? '',
        createdByName: existing?.createdByName ?? '',
      );

      await financialsRepository.saveCollection(collection);
    } catch (e) {
      emitIfCurrent(g, CollectionsError(message: friendlyErrorMessage(e)));
      return false;
    }
    // Only reload once the write is confirmed, so a failed save cannot look
    // like a successful one to the caller.
    await loadCollections(farmId);
    return true;
  }

  Future<bool> deleteCollection(String id, String farmId) async {
    final g = sessionGen;
    try {
      await financialsRepository.deleteCollection(id);
    } catch (e) {
      emitIfCurrent(g, CollectionsError(message: friendlyErrorMessage(e)));
      return false;
    }
    await loadCollections(farmId);
    return true;
  }
}
