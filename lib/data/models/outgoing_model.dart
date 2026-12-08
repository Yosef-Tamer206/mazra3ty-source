import 'package:hive/hive.dart';
import '../../domain/entities/outgoing_entity.dart';

part 'outgoing_model.g.dart';

@HiveType(typeId: 7)
class OutgoingModel extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String farmId;

  @HiveField(2)
  final String title;

  @HiveField(3)
  final double amount;

  @HiveField(4)
  final DateTime createdAt;

  @HiveField(5)
  final DateTime updatedAt;

  @HiveField(6)
  final String? notes;

  @HiveField(7)
  final String? sourceCollectionId;

  @HiveField(8)
  final bool? isAutomatic;

  OutgoingModel({
    required this.id,
    required this.farmId,
    required this.title,
    required this.amount,
    required this.createdAt,
    required this.updatedAt,
    this.notes,
    this.sourceCollectionId,
    this.isAutomatic,
  });

  factory OutgoingModel.fromEntity(OutgoingEntity entity) {
    return OutgoingModel(
      id: entity.id,
      farmId: entity.farmId,
      title: entity.title,
      amount: entity.amount.truncateToDouble(),
      createdAt: entity.createdAt,
      updatedAt: entity.updatedAt,
      notes: entity.notes,
      sourceCollectionId: entity.sourceCollectionId,
      isAutomatic: entity.isAutomatic,
    );
  }

  OutgoingEntity toEntity() {
    return OutgoingEntity(
      id: id,
      farmId: farmId,
      title: title,
      amount: amount.truncateToDouble(),
      notes: notes ?? '',
      sourceCollectionId: sourceCollectionId,
      isAutomatic: isAutomatic ?? false,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
