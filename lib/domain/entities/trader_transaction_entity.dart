import 'package:equatable/equatable.dart';

class TraderAccountEntryEntity extends Equatable {
  final int cageCount;
  final double weight;

  const TraderAccountEntryEntity({
    required this.cageCount,
    required this.weight,
  });

  Map<String, dynamic> toJson() {
    return {
      'cageCount': cageCount,
      'weight': weight,
    };
  }

  factory TraderAccountEntryEntity.fromJson(Map<String, dynamic> json) {
    return TraderAccountEntryEntity(
      cageCount: json['cageCount'] as int? ?? 0,
      weight: (json['weight'] as num?)?.toDouble() ?? 0.0,
    );
  }

  @override
  List<Object?> get props => [cageCount, weight];
}

class TraderTransactionEntity extends Equatable {
  final String id;
  final String traderId;
  final String farmId;
  final String vehicleNumber;
  final List<TraderAccountEntryEntity> entries;
  final int totalCages;
  final double totalWeight;
  final double cageWeight;
  final double netCageWeight;
  final double netWeight;
  final double pricePerKg;
  final double totalAmount;
  final double receivedAmount;
  final double remainingAmount;
  final bool isDueToTrader;
  final double cashAmount;
  final double walletAmount;
  final double instapayAmount;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String createdBy;
  final String createdByName;

  const TraderTransactionEntity({
    required this.id,
    required this.traderId,
    required this.farmId,
    required this.vehicleNumber,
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
    this.cashAmount = 0.0,
    this.walletAmount = 0.0,
    this.instapayAmount = 0.0,
    required this.createdAt,
    required this.updatedAt,
    this.createdBy = '',
    this.createdByName = '',
  });

  TraderTransactionEntity copyWith({
    String? id,
    String? traderId,
    String? farmId,
    String? vehicleNumber,
    List<TraderAccountEntryEntity>? entries,
    int? totalCages,
    double? totalWeight,
    double? cageWeight,
    double? netCageWeight,
    double? netWeight,
    double? pricePerKg,
    double? totalAmount,
    double? receivedAmount,
    double? remainingAmount,
    bool? isDueToTrader,
    double? cashAmount,
    double? walletAmount,
    double? instapayAmount,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    String? createdByName,
  }) {
    return TraderTransactionEntity(
      id: id ?? this.id,
      traderId: traderId ?? this.traderId,
      farmId: farmId ?? this.farmId,
      vehicleNumber: vehicleNumber ?? this.vehicleNumber,
      entries: entries ?? this.entries,
      totalCages: totalCages ?? this.totalCages,
      totalWeight: totalWeight ?? this.totalWeight,
      cageWeight: cageWeight ?? this.cageWeight,
      netCageWeight: netCageWeight ?? this.netCageWeight,
      netWeight: netWeight ?? this.netWeight,
      pricePerKg: pricePerKg ?? this.pricePerKg,
      totalAmount: totalAmount ?? this.totalAmount,
      receivedAmount: receivedAmount ?? this.receivedAmount,
      remainingAmount: remainingAmount ?? this.remainingAmount,
      isDueToTrader: isDueToTrader ?? this.isDueToTrader,
      cashAmount: cashAmount ?? this.cashAmount,
      walletAmount: walletAmount ?? this.walletAmount,
      instapayAmount: instapayAmount ?? this.instapayAmount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      createdByName: createdByName ?? this.createdByName,
    );
  }

  @override
  List<Object?> get props => [
        id,
        traderId,
        farmId,
        vehicleNumber,
        entries,
        totalCages,
        totalWeight,
        cageWeight,
        netCageWeight,
        netWeight,
        pricePerKg,
        totalAmount,
        receivedAmount,
        remainingAmount,
        isDueToTrader,
        cashAmount,
        walletAmount,
        instapayAmount,
        createdAt,
        updatedAt,
        createdBy,
        createdByName,
      ];
}
