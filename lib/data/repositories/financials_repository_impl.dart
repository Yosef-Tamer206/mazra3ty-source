import '../../domain/entities/collection_entity.dart';
import '../../domain/entities/outgoing_entity.dart';
import '../../domain/repositories/financials_repository.dart';
import '../../core/utils/id_generator.dart';
import '../datasources/remote/supabase_data_source.dart';

class FinancialsRepositoryImpl implements FinancialsRepository {
  final SupabaseDataSource remote;

  FinancialsRepositoryImpl({required this.remote});

  @override
  Future<List<CollectionEntity>> getCollections(String farmId) =>
      remote.getCollections(farmId);

  @override
  Future<void> saveCollection(CollectionEntity collection) async {
    await remote.saveCollection(collection,
        byUserId: remote.byUserId, byName: remote.byName);
    // A remaining paid by e-wallet or InstaPay is also an outgoing line
    // (same rule as the original app). Cash or no remaining removes the line.
    // Method names are stored in the UI language, so match Arabic and English.
    final method = collection.remainingPaymentMethod.trim().toLowerCase();
    const electronicMethods = {
      'محفظة إلكترونية', 'إنستا باي', 'e-wallet', 'ewallet', 'instapay',
    };
    final electronic = electronicMethods.contains(method) && collection.remaining > 0;
    if (electronic) {
      final existing = await remote.getAutoOutgoingFor(collection.id);
      final now = DateTime.now();
      await remote.saveOutgoing(
        OutgoingEntity(
          id: (existing?['id'] as String?) ?? newId(),
          farmId: collection.farmId,
          title: '${collection.traderName} - ${collection.remainingPaymentMethod}',
          amount: collection.remaining.truncateToDouble(),
          notes: 'تحصيل تاجر - ${collection.remainingPaymentMethod}',
          sourceCollectionId: collection.id,
          isAutomatic: true,
          createdBy: (existing?['created_by'] as String?) ?? '',
          createdByName: (existing?['created_by_name'] as String?) ?? '',
          createdAt: DateTime.tryParse(existing?['created_at']?.toString() ?? '') ?? now,
          updatedAt: now,
        ),
        byUserId: remote.byUserId,
        byName: remote.byName,
      );
    } else {
      await remote.deleteAutoOutgoingFor(collection.id);
    }
  }

  @override
  Future<void> deleteCollection(String id) => remote.deleteCollection(id);

  @override
  Future<List<OutgoingEntity>> getOutgoings(String farmId) =>
      remote.getOutgoings(farmId);

  @override
  Future<void> saveOutgoing(OutgoingEntity outgoing) =>
      remote.saveOutgoing(outgoing, byUserId: remote.byUserId, byName: remote.byName);

  @override
  Future<void> deleteOutgoing(String id) => remote.deleteOutgoing(id);

  @override
  Future<String> getOutgoingsNote(String farmId) => remote.getOutgoingsNote(farmId);

  @override
  Future<void> saveOutgoingsNote(String farmId, String note) =>
      remote.saveOutgoingsNote(farmId, note);

  @override
  Future<void> clearOutgoingsNote(String farmId) =>
      remote.saveOutgoingsNote(farmId, '');

  @override
  Future<void> clearWorkingFinancials(String farmId) async {
    final cols = await remote.getCollections(farmId);
    for (final c in cols) {
      await remote.deleteCollection(c.id);
    }
    final outs = await remote.getOutgoings(farmId);
    for (final o in outs) {
      await remote.deleteOutgoing(o.id);
    }
    await remote.saveOutgoingsNote(farmId, '');
  }
}
