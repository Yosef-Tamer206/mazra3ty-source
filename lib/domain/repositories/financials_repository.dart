import '../entities/collection_entity.dart';
import '../entities/outgoing_entity.dart';

abstract class FinancialsRepository {
  Future<List<CollectionEntity>> getCollections(String farmId);
  Future<void> saveCollection(CollectionEntity collection);
  Future<void> deleteCollection(String id);

  Future<List<OutgoingEntity>> getOutgoings(String farmId);
  Future<void> saveOutgoing(OutgoingEntity outgoing);
  Future<void> deleteOutgoing(String id);

  Future<String> getOutgoingsNote(String farmId);
  Future<void> saveOutgoingsNote(String farmId, String note);
  Future<void> clearOutgoingsNote(String farmId);

  Future<void> clearWorkingFinancials(String farmId);
}
