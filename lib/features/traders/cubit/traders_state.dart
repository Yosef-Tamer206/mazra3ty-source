import 'package:equatable/equatable.dart';
import '../../../domain/entities/trader_entity.dart';
import '../../../domain/entities/trader_transaction_entity.dart';

abstract class TradersState extends Equatable {
  const TradersState();

  @override
  List<Object?> get props => [];
}

class TradersInitial extends TradersState {}

class TradersLoading extends TradersState {}

class TradersLoaded extends TradersState {
  final List<TraderEntity> traders;
  final List<TraderTransactionEntity> allTransactions;
  final double totalCalculatedAmount;
  final double totalReceivedAmount;
  final double totalRemainingAmount;
  final double totalDueAmount;
  final double totalNetWeight;

  const TradersLoaded({
    required this.traders,
    required this.allTransactions,
    required this.totalCalculatedAmount,
    required this.totalReceivedAmount,
    required this.totalRemainingAmount,
    required this.totalDueAmount,
    required this.totalNetWeight,
  });

  @override
  List<Object?> get props => [
        traders,
        allTransactions,
        totalCalculatedAmount,
        totalReceivedAmount,
        totalRemainingAmount,
        totalDueAmount,
        totalNetWeight,
      ];
}

class TradersEmpty extends TradersState {}

class TradersError extends TradersState {
  final String message;

  const TradersError({required this.message});

  @override
  List<Object?> get props => [message];
}

class TraderActionSuccess extends TradersState {
  final String message;

  const TraderActionSuccess({required this.message});

  @override
  List<Object?> get props => [message];
}
