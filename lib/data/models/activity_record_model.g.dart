// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'activity_record_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ActivityRecordModelAdapter extends TypeAdapter<ActivityRecordModel> {
  @override
  final int typeId = 3;

  @override
  ActivityRecordModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ActivityRecordModel(
      id: fields[0] as String,
      relatedTraderId: fields[1] as String,
      operationType: fields[2] as OperationType,
      title: fields[3] as String,
      financialImpact: fields[4] as double,
      createdAt: fields[5] as DateTime,
      transactionSnapshot: (fields[6] as Map?)?.cast<dynamic, dynamic>(),
      farmId: fields[7] as String?,
      farmName: fields[8] as String?,
      isEdited: fields[9] as bool?,
    );
  }

  @override
  void write(BinaryWriter writer, ActivityRecordModel obj) {
    writer
      ..writeByte(10)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.relatedTraderId)
      ..writeByte(2)
      ..write(obj.operationType)
      ..writeByte(3)
      ..write(obj.title)
      ..writeByte(4)
      ..write(obj.financialImpact)
      ..writeByte(5)
      ..write(obj.createdAt)
      ..writeByte(6)
      ..write(obj.transactionSnapshot)
      ..writeByte(7)
      ..write(obj.farmId)
      ..writeByte(8)
      ..write(obj.farmName)
      ..writeByte(9)
      ..write(obj.isEdited);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActivityRecordModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
