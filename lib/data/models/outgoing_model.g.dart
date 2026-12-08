// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'outgoing_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class OutgoingModelAdapter extends TypeAdapter<OutgoingModel> {
  @override
  final int typeId = 7;

  @override
  OutgoingModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return OutgoingModel(
      id: fields[0] as String,
      farmId: fields[1] as String,
      title: fields[2] as String,
      amount: fields[3] as double,
      createdAt: fields[4] as DateTime,
      updatedAt: fields[5] as DateTime,
      notes: fields[6] as String?,
      sourceCollectionId: fields[7] as String?,
      isAutomatic: fields[8] as bool?,
    );
  }

  @override
  void write(BinaryWriter writer, OutgoingModel obj) {
    writer
      ..writeByte(9)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.farmId)
      ..writeByte(2)
      ..write(obj.title)
      ..writeByte(3)
      ..write(obj.amount)
      ..writeByte(4)
      ..write(obj.createdAt)
      ..writeByte(5)
      ..write(obj.updatedAt)
      ..writeByte(6)
      ..write(obj.notes)
      ..writeByte(7)
      ..write(obj.sourceCollectionId)
      ..writeByte(8)
      ..write(obj.isAutomatic);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OutgoingModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
