import 'package:equatable/equatable.dart';
import '../../../../domain/entities/farm_entity.dart';

abstract class FarmState extends Equatable {
  const FarmState();

  @override
  List<Object?> get props => [];
}

class FarmInitial extends FarmState {}

class FarmLoading extends FarmState {}

class FarmLoaded extends FarmState {
  final FarmEntity farm;
  final List<FarmEntity> allFarms;

  const FarmLoaded({
    required this.farm,
    this.allFarms = const [],
  });

  @override
  List<Object?> get props => [farm, allFarms];
}

class FarmEmpty extends FarmState {
  final List<FarmEntity> allFarms;

  const FarmEmpty({this.allFarms = const []});

  @override
  List<Object?> get props => [allFarms];
}

class FarmError extends FarmState {
  final String message;

  const FarmError({required this.message});

  @override
  List<Object?> get props => [message];
}
