import 'package:hive/hive.dart';
import '../../domain/entities/trader_entity.dart';

part 'trader_model.g.dart';

@HiveType(typeId: 1)
class TraderModel extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String name;

  @HiveField(2)
  final String vehicleNumber;

  @HiveField(3)
  final DateTime createdAt;

  @HiveField(4)
  final DateTime updatedAt;

  @HiveField(5)
  final String? farmId;

  TraderModel({
    required this.id,
    required this.name,
    required this.vehicleNumber,
    required this.createdAt,
    required this.updatedAt,
    this.farmId,
  });

  factory TraderModel.fromEntity(TraderEntity entity) {
    return TraderModel(
      id: entity.id,
      farmId: entity.farmId,
      name: entity.name,
      vehicleNumber: entity.vehicleNumber,
      createdAt: entity.createdAt,
      updatedAt: entity.updatedAt,
    );
  }

  TraderEntity toEntity({String defaultFarmId = ''}) {
    return TraderEntity(
      id: id,
      farmId: farmId ?? defaultFarmId,
      name: name,
      vehicleNumber: vehicleNumber,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
