import '../../domain/entities/activity_record_entity.dart';
import '../../domain/repositories/records_repository.dart';
import '../datasources/remote/supabase_data_source.dart';

class RecordsRepositoryImpl implements RecordsRepository {
  final SupabaseDataSource remote;

  RecordsRepositoryImpl({required this.remote});

  @override
  Future<List<ActivityRecordEntity>> getRecords([String? farmId]) async {
    if (farmId == null || farmId.isEmpty) return [];
    return remote.getRecords(farmId);
  }

  @override
  Future<void> addRecord(ActivityRecordEntity record) async {
    await remote.addRecord(record, byUserId: remote.byUserId, byName: remote.byName);
  }

  @override
  Future<void> deleteRecord(String id) async {
    await remote.deleteRecord(id);
  }
}
