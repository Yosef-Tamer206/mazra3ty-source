// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'trader_transaction_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class TraderAccountEntryModelAdapter
    extends TypeAdapter<TraderAccountEntryModel> {
  @override
  final int typeId = 4;

  @override
  TraderAccountEntryModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return TraderAccountEntryModel(
      cageCount: fields[0] as int,
      weight: fields[1] as double,
    );
  }

  @override
  void write(BinaryWriter writer, TraderAccountEntryModel obj) {
    writer
      ..writeByte(2)
      ..writeByte(0)
      ..write(obj.cageCount)
      ..writeByte(1)
      ..write(obj.weight);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TraderAccountEntryModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class TraderTransactionModelAdapter
    extends TypeAdapter<TraderTransactionModel> {
  @override
  final int typeId = 5;

  @override
  TraderTransactionModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return TraderTransactionModel(
      id: fields[0] as String,
      traderId: fields[1] as String,
      entries: (fields[2] as List).cast<TraderAccountEntryModel>(),
      totalCages: fields[3] as int,
      totalWeight: fields[4] as double,
      cageWeight: fields[5] as double,
      netCageWeight: fields[6] as double,
      netWeight: fields[7] as double,
      pricePerKg: fields[8] as double,
      totalAmount: fields[9] as double,
      receivedAmount: fields[10] as double,
      remainingAmount: fields[11] as double,
      isDueToTrader: fields[12] as bool,
      createdAt: fields[13] as DateTime,
      updatedAt: fields[14] as DateTime,
      vehicleNumber: fields[15] as String?,
      farmId: fields[16] as String?,
      cashAmount: fields[17] as double?,
      walletAmount: fields[18] as double?,
      instapayAmount: fields[19] as double?,
    );
  }

  @override
  void write(BinaryWriter writer, TraderTransactionModel obj) {
    writer
      ..writeByte(20)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.traderId)
      ..writeByte(2)
      ..write(obj.entries)
      ..writeByte(3)
      ..write(obj.totalCages)
      ..writeByte(4)
      ..write(obj.totalWeight)
      ..writeByte(5)
      ..write(obj.cageWeight)
      ..writeByte(6)
      ..write(obj.netCageWeight)
      ..writeByte(7)
      ..write(obj.netWeight)
      ..writeByte(8)
      ..write(obj.pricePerKg)
      ..writeByte(9)
      ..write(obj.totalAmount)
      ..writeByte(10)
      ..write(obj.receivedAmount)
      ..writeByte(11)
      ..write(obj.remainingAmount)
      ..writeByte(12)
      ..write(obj.isDueToTrader)
      ..writeByte(13)
      ..write(obj.createdAt)
      ..writeByte(14)
      ..write(obj.updatedAt)
      ..writeByte(15)
      ..write(obj.vehicleNumber)
      ..writeByte(16)
      ..write(obj.farmId)
      ..writeByte(17)
      ..write(obj.cashAmount)
      ..writeByte(18)
      ..write(obj.walletAmount)
      ..writeByte(19)
      ..write(obj.instapayAmount);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TraderTransactionModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
