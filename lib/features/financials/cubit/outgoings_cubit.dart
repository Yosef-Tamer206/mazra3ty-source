import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/utils/session_guard.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/constants/app_strings.dart';
import '../../../domain/entities/outgoing_entity.dart';
import '../../../domain/repositories/farm_repository.dart';
import '../../../domain/repositories/financials_repository.dart';
import 'outgoings_state.dart';
import '../../../core/utils/error_messages.dart';

class OutgoingsCubit extends Cubit<OutgoingsState> with SessionGuard<OutgoingsState> {
  final FinancialsRepository financialsRepository;
  final FarmRepository farmRepository;

  OutgoingsCubit({
    required this.financialsRepository,
    required this.farmRepository,
  }) : super(OutgoingsInitial());

  Future<void> loadOutgoings([String? farmId, bool silent = false]) async {
    final g = sessionGen;
    if (!silent) emitIfCurrent(g, OutgoingsLoading());
    try {
      String fId = farmId ?? '';
      if (fId.isEmpty) {
        final activeFarm = await farmRepository.getActiveFarm();
        fId = activeFarm?.id ?? '';
      }

      if (fId.isEmpty) {
        emitIfCurrent(g, const OutgoingsLoaded(
          outgoings: [],
          totalOutgoings: 0.0,
        ));
        return;
      }

      final outgoings = await financialsRepository.getOutgoings(fId);
      final note = await financialsRepository.getOutgoingsNote(fId);

      double total = 0.0;
      for (final out in outgoings) {
        total += out.amount.truncateToDouble();
      }

      emitIfCurrent(g, OutgoingsLoaded(
        outgoings: outgoings,
        totalOutgoings: total.truncateToDouble(),
        sessionNote: note,
      ));
    } catch (e) {
      emitIfCurrent(g, OutgoingsError(message: friendlyErrorMessage(e)));
    }
  }

  Future<void> saveSessionNote(String farmId, String note) async {
    final g = sessionGen;
    try {
      await financialsRepository.saveOutgoingsNote(farmId, note);
      if (state is OutgoingsLoaded) {
        final curr = state as OutgoingsLoaded;
        emitIfCurrent(g, OutgoingsLoaded(
          outgoings: curr.outgoings,
          totalOutgoings: curr.totalOutgoings,
          sessionNote: note,
        ));
      }
    } catch (e) {
      emitIfCurrent(g, OutgoingsError(message: friendlyErrorMessage(e)));
    }
  }

  Future<void> saveOutgoing({
    String? id,
    required String farmId,
    required String title,
    required double amount,
    String? notes,
    bool isAutomatic = false,
    String? sourceCollectionId,
  }) async {
    final g = sessionGen;
    if (title.trim().isEmpty) {
      emitIfCurrent(g, OutgoingsError(message: AppStrings.itemRequired));
      return;
    }

    try {
      final now = DateTime.now();
      final outgoing = OutgoingEntity(
        id: id ?? newId(),
        farmId: farmId,
        title: title.trim(),
        amount: amount.truncateToDouble(),
        notes: notes?.trim() ?? '',
        isAutomatic: isAutomatic,
        sourceCollectionId: sourceCollectionId,
        createdAt: now,
        updatedAt: now,
      );

      await financialsRepository.saveOutgoing(outgoing);
      await loadOutgoings(farmId);
    } catch (e) {
      emitIfCurrent(g, OutgoingsError(message: friendlyErrorMessage(e)));
    }
  }

  Future<void> deleteOutgoing(String id, String farmId) async {
    final g = sessionGen;
    try {
      await financialsRepository.deleteOutgoing(id);
      await loadOutgoings(farmId);
    } catch (e) {
      emitIfCurrent(g, OutgoingsError(message: friendlyErrorMessage(e)));
    }
  }
}
