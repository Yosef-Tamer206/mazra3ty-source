import 'package:hive/hive.dart';
import '../../domain/entities/trader_transaction_entity.dart';

part 'trader_transaction_model.g.dart';

@HiveType(typeId: 4)
class TraderAccountEntryModel extends HiveObject {
  @HiveField(0)
  final int cageCount;

  @HiveField(1)
  final double weight;

  TraderAccountEntryModel({
    required this.cageCount,
    required this.weight,
  });

  factory TraderAccountEntryModel.fromEntity(TraderAccountEntryEntity entity) {
    return TraderAccountEntryModel(
      cageCount: entity.cageCount,
      weight: entity.weight,
    );
  }

  TraderAccountEntryEntity toEntity() {
    return TraderAccountEntryEntity(
      cageCount: cageCount,
      weight: weight,
    );
  }
}

@HiveType(typeId: 5)
class TraderTransactionModel extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String traderId;

  @HiveField(2)
  final List<TraderAccountEntryModel> entries;

  @HiveField(3)
  final int totalCages;

  @HiveField(4)
  final double totalWeight;

  @HiveField(5)
  final double cageWeight;

  @HiveField(6)
  final double netCageWeight;

  @HiveField(7)
  final double netWeight;

  @HiveField(8)
  final double pricePerKg;

  @HiveField(9)
  final double totalAmount;

  @HiveField(10)
  final double receivedAmount;

  @HiveField(11)
  final double remainingAmount;

  @HiveField(12)
  final bool isDueToTrader;

  @HiveField(13)
  final DateTime createdAt;

  @HiveField(14)
  final DateTime updatedAt;

  @HiveField(15)
  final String? vehicleNumber;

  @HiveField(16)
  final String? farmId;

  @HiveField(17)
  final double? cashAmount;

  @HiveField(18)
  final double? walletAmount;

  @HiveField(19)
  final double? instapayAmount;

  TraderTransactionModel({
    required this.id,
    required this.traderId,
    required this.entries,
    required this.totalCages,
    required this.totalWeight,
    required this.cageWeight,
    required this.netCageWeight,
    required this.netWeight,
    required this.pricePerKg,
    required this.totalAmount,
    required this.receivedAmount,
    required this.remainingAmount,
    required this.isDueToTrader,
    required this.createdAt,
    required this.updatedAt,
    this.vehicleNumber,
    this.farmId,
    this.cashAmount,
    this.walletAmount,
    this.instapayAmount,
  });

  factory TraderTransactionModel.fromEntity(TraderTransactionEntity entity) {
    return TraderTransactionModel(
      id: entity.id,
      traderId: entity.traderId,
      farmId: entity.farmId,
      vehicleNumber: entity.vehicleNumber,
      entries: entity.entries
          .map((e) => TraderAccountEntryModel.fromEntity(e))
          .toList(),
      totalCages: entity.totalCages,
      totalWeight: entity.totalWeight,
      cageWeight: entity.cageWeight,
      netCageWeight: entity.netCageWeight,
      netWeight: entity.netWeight,
      pricePerKg: entity.pricePerKg,
      totalAmount: entity.totalAmount,
      receivedAmount: entity.receivedAmount,
      remainingAmount: entity.remainingAmount,
      isDueToTrader: entity.isDueToTrader,
      cashAmount: entity.cashAmount,
      walletAmount: entity.walletAmount,
      instapayAmount: entity.instapayAmount,
      createdAt: entity.createdAt,
      updatedAt: entity.updatedAt,
    );
  }

  TraderTransactionEntity toEntity({String defaultFarmId = '', String defaultVehicleNumber = ''}) {
    final bool isLegacy = cashAmount == null && walletAmount == null && instapayAmount == null;
    final double finalCash = isLegacy ? receivedAmount : (cashAmount ?? 0.0);
    final double finalWallet = walletAmount ?? 0.0;
    final double finalInstapay = instapayAmount ?? 0.0;

    return TraderTransactionEntity(
      id: id,
      traderId: traderId,
      farmId: farmId ?? defaultFarmId,
      vehicleNumber: vehicleNumber ?? defaultVehicleNumber,
      entries: entries.map((e) => e.toEntity()).toList(),
      totalCages: totalCages,
      totalWeight: totalWeight,
      cageWeight: cageWeight,
      netCageWeight: netCageWeight,
      netWeight: netWeight,
      pricePerKg: pricePerKg,
      totalAmount: totalAmount,
      receivedAmount: receivedAmount,
      remainingAmount: remainingAmount,
      isDueToTrader: isDueToTrader,
      cashAmount: finalCash,
      walletAmount: finalWallet,
      instapayAmount: finalInstapay,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
