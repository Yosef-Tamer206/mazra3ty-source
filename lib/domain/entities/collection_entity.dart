import 'package:equatable/equatable.dart';

class CollectionEntity extends Equatable {
  final String id;
  final String farmId;
  final String traderName;
  final double amount;
  final double remaining;
  final String remainingPaymentMethod;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String createdBy;
  final String createdByName;
  final String traderId;

  const CollectionEntity({
    required this.id,
    required this.farmId,
    required this.traderName,
    required this.amount,
    this.remaining = 0.0,
    this.remainingPaymentMethod = 'نقدي',
    required this.createdAt,
    required this.updatedAt,
    this.createdBy = '',
    this.createdByName = '',
    this.traderId = '',
  });

  CollectionEntity copyWith({
    String? id,
    String? farmId,
    String? traderName,
    double? amount,
    double? remaining,
    String? remainingPaymentMethod,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    String? createdByName,
    String? traderId,
  }) {
    return CollectionEntity(
      id: id ?? this.id,
      farmId: farmId ?? this.farmId,
      traderName: traderName ?? this.traderName,
      amount: amount ?? this.amount,
      remaining: remaining ?? this.remaining,
      remainingPaymentMethod: remainingPaymentMethod ?? this.remainingPaymentMethod,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      createdByName: createdByName ?? this.createdByName,
      traderId: traderId ?? this.traderId,
    );
  }

  @override
  List<Object?> get props => [
        id,
        farmId,
        traderName,
        amount,
        remaining,
        remainingPaymentMethod,
        createdAt,
        updatedAt,
        createdBy,
        createdByName,
        traderId,
      ];
}
