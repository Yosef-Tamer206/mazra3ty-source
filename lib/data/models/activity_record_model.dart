import 'package:hive/hive.dart';
import '../../domain/entities/activity_record_entity.dart';

part 'activity_record_model.g.dart';

class OperationTypeAdapter extends TypeAdapter<OperationType> {
  @override
  final int typeId = 2;

  @override
  OperationType read(BinaryReader reader) {
    final index = reader.readByte();
    return OperationType.values[index];
  }

  @override
  void write(BinaryWriter writer, OperationType obj) {
    writer.writeByte(obj.index);
  }
}

@HiveType(typeId: 3)
class ActivityRecordModel extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String relatedTraderId;

  @HiveField(2)
  final OperationType operationType;

  @HiveField(3)
  final String title;

  @HiveField(4)
  final double financialImpact;

  @HiveField(5)
  final DateTime createdAt;

  @HiveField(6)
  final Map<dynamic, dynamic>? transactionSnapshot;

  @HiveField(7)
  final String? farmId;

  @HiveField(8)
  final String? farmName;

  @HiveField(9)
  final bool? isEdited;

  ActivityRecordModel({
    required this.id,
    required this.relatedTraderId,
    required this.operationType,
    required this.title,
    required this.financialImpact,
    required this.createdAt,
    this.transactionSnapshot,
    this.farmId,
    this.farmName,
    this.isEdited,
  });

  factory ActivityRecordModel.fromEntity(ActivityRecordEntity entity) {
    return ActivityRecordModel(
      id: entity.id,
      relatedTraderId: entity.relatedTraderId,
      operationType: entity.operationType,
      title: entity.title,
      financialImpact: entity.financialImpact,
      createdAt: entity.createdAt,
      transactionSnapshot: entity.transactionSnapshot,
      farmId: entity.farmId,
      farmName: entity.farmName,
      isEdited: entity.isEdited,
    );
  }

  ActivityRecordEntity toEntity({String defaultFarmId = '', String defaultFarmName = ''}) {
    final snapshotMap = transactionSnapshot?.cast<String, dynamic>();
    final snapshotFarmId = snapshotMap?['farmId'] as String?;
    final snapshotFarmName = snapshotMap?['farmName'] as String?;

    final resolvedFarmId = (farmId != null && farmId!.isNotEmpty)
        ? farmId!
        : ((snapshotFarmId != null && snapshotFarmId.isNotEmpty)
            ? snapshotFarmId
            : defaultFarmId);
    final resolvedFarmName = (farmName != null && farmName!.isNotEmpty)
        ? farmName!
        : ((snapshotFarmName != null && snapshotFarmName.isNotEmpty)
            ? snapshotFarmName
            : defaultFarmName);

    return ActivityRecordEntity(
      id: id,
      farmId: resolvedFarmId,
      farmName: resolvedFarmName,
      relatedTraderId: relatedTraderId,
      operationType: operationType,
      title: title,
      financialImpact: financialImpact,
      createdAt: createdAt,
      isEdited: isEdited ?? snapshotMap?['isEdited'] as bool? ?? false,
      transactionSnapshot: snapshotMap,
    );
  }
}
