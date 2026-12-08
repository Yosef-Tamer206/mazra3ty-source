import '../entities/activity_record_entity.dart';

abstract class RecordsRepository {
  Future<List<ActivityRecordEntity>> getRecords([String? farmId]);
  Future<void> addRecord(ActivityRecordEntity record);
  Future<void> deleteRecord(String id);
}
