import 'package:hive/hive.dart';
import '../../domain/entities/collection_entity.dart';

part 'collection_model.g.dart';

@HiveType(typeId: 6)
class CollectionModel extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String farmId;

  @HiveField(2)
  final String traderName;

  @HiveField(3)
  final double amount;

  @HiveField(4)
  final DateTime createdAt;

  @HiveField(5)
  final DateTime updatedAt;

  @HiveField(6)
  final double remaining;

  @HiveField(7)
  final String? remainingPaymentMethod;

  CollectionModel({
    required this.id,
    required this.farmId,
    required this.traderName,
    required this.amount,
    required this.createdAt,
    required this.updatedAt,
    this.remaining = 0.0,
    this.remainingPaymentMethod = 'نقدي',
  });

  factory CollectionModel.fromEntity(CollectionEntity entity) {
    return CollectionModel(
      id: entity.id,
      farmId: entity.farmId,
      traderName: entity.traderName,
      amount: entity.amount.truncateToDouble(),
      createdAt: entity.createdAt,
      updatedAt: entity.updatedAt,
      remaining: entity.remaining.truncateToDouble(),
      remainingPaymentMethod: entity.remainingPaymentMethod,
    );
  }

  CollectionEntity toEntity() {
    return CollectionEntity(
      id: id,
      farmId: farmId,
      traderName: traderName,
      amount: amount.truncateToDouble(),
      remaining: remaining.truncateToDouble(),
      remainingPaymentMethod: remainingPaymentMethod ?? 'نقدي',
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
