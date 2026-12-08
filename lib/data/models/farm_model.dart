import 'package:hive/hive.dart';
import '../../domain/entities/farm_entity.dart';

part 'farm_model.g.dart';

@HiveType(typeId: 0)
class FarmModel extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String farmName;

  @HiveField(2)
  final String ownerName;

  @HiveField(3)
  final DateTime createdAt;

  @HiveField(4)
  final DateTime updatedAt;

  @HiveField(5)
  final bool? isActive;

  @HiveField(6)
  final String? avatarPath;

  FarmModel({
    required this.id,
    required this.farmName,
    required this.ownerName,
    required this.createdAt,
    required this.updatedAt,
    this.isActive,
    this.avatarPath,
  });

  factory FarmModel.fromEntity(FarmEntity entity) {
    return FarmModel(
      id: entity.id,
      farmName: entity.farmName,
      ownerName: entity.ownerName,
      createdAt: entity.createdAt,
      updatedAt: entity.updatedAt,
      isActive: entity.isActive,
      avatarPath: entity.avatarPath,
    );
  }

  FarmEntity toEntity() {
    return FarmEntity(
      id: id,
      farmName: farmName,
      ownerName: ownerName,
      createdAt: createdAt,
      updatedAt: updatedAt,
      isActive: isActive ?? true,
      avatarPath: avatarPath,
    );
  }
}
