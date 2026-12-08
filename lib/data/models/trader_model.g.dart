// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'trader_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class TraderModelAdapter extends TypeAdapter<TraderModel> {
  @override
  final int typeId = 1;

  @override
  TraderModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return TraderModel(
      id: fields[0] as String,
      name: fields[1] as String,
      vehicleNumber: fields[2] as String,
      createdAt: fields[3] as DateTime,
      updatedAt: fields[4] as DateTime,
      farmId: fields[5] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, TraderModel obj) {
    writer
      ..writeByte(6)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.vehicleNumber)
      ..writeByte(3)
      ..write(obj.createdAt)
      ..writeByte(4)
      ..write(obj.updatedAt)
      ..writeByte(5)
      ..write(obj.farmId);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TraderModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
