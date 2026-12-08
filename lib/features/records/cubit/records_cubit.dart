import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/utils/session_guard.dart';
import '../../../../domain/entities/activity_record_entity.dart';
import '../../../../domain/repositories/farm_repository.dart';
import '../../../../domain/repositories/records_repository.dart';
import 'records_state.dart';
import '../../../core/utils/error_messages.dart';

class RecordsCubit extends Cubit<RecordsState> with SessionGuard<RecordsState> {
  final RecordsRepository recordsRepository;
  final FarmRepository farmRepository;

  RecordsCubit({
    required this.recordsRepository,
    required this.farmRepository,
  }) : super(RecordsInitial());

  Future<void> loadRecords([String? farmId]) async {
    final g = sessionGen;
    emitIfCurrent(g, RecordsLoading());
    try {
      String fId = farmId ?? '';
      if (fId.isEmpty) {
        final activeFarm = await farmRepository.getActiveFarm();
        fId = activeFarm?.id ?? '';
      }

      if (fId.isEmpty) {
        emitIfCurrent(g, RecordsEmpty());
        return;
      }

      final records = await recordsRepository.getRecords(fId);
      if (records.isEmpty) {
        emitIfCurrent(g, RecordsEmpty());
      } else {
        emitIfCurrent(g, RecordsLoaded(records: records));
      }
    } catch (e) {
      emitIfCurrent(g, RecordsError(message: friendlyErrorMessage(e)));
    }
  }

  Future<void> addRecord(ActivityRecordEntity record) async {
    final g = sessionGen;
    try {
      await recordsRepository.addRecord(record);
      await loadRecords(record.farmId);
    } catch (e) {
      emitIfCurrent(g, RecordsError(message: friendlyErrorMessage(e)));
    }
  }

  Future<void> deleteRecord(String recordId) async {
    final g = sessionGen;
    try {
      final activeFarm = await farmRepository.getActiveFarm();
      await recordsRepository.deleteRecord(recordId);
      await loadRecords(activeFarm?.id);
    } catch (e) {
      emitIfCurrent(g, RecordsError(message: friendlyErrorMessage(e)));
    }
  }
}
