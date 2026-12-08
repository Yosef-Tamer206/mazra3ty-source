import 'package:equatable/equatable.dart';

enum OperationType { addTrader, enterAccounts, updateTrader, deleteTrader, dailySettlement, collection, outgoing }

class ActivityRecordEntity extends Equatable {
  final String id;
  final String farmId;
  final String farmName;
  final String relatedTraderId;
  final OperationType operationType;
  final String title;
  final double financialImpact;
  final DateTime createdAt;
  final bool isEdited;
  final Map<String, dynamic>? transactionSnapshot;
  final String createdBy;
  final String createdByName;

  const ActivityRecordEntity({
    required this.id,
    required this.farmId,
    required this.farmName,
    required this.relatedTraderId,
    required this.operationType,
    required this.title,
    required this.financialImpact,
    required this.createdAt,
    this.isEdited = false,
    this.transactionSnapshot,
    this.createdBy = '',
    this.createdByName = '',
  });

  @override
  List<Object?> get props => [
        id,
        farmId,
        farmName,
        relatedTraderId,
        operationType,
        title,
        financialImpact,
        createdAt,
        isEdited,
        transactionSnapshot,
        createdBy,
        createdByName,
      ];
}
