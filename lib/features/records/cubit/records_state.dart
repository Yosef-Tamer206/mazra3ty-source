import 'package:equatable/equatable.dart';
import '../../../../domain/entities/activity_record_entity.dart';

abstract class RecordsState extends Equatable {
  const RecordsState();

  @override
  List<Object?> get props => [];
}

class RecordsInitial extends RecordsState {}

class RecordsLoading extends RecordsState {}

class RecordsLoaded extends RecordsState {
  final List<ActivityRecordEntity> records;

  const RecordsLoaded({required this.records});

  @override
  List<Object?> get props => [records];
}

class RecordsEmpty extends RecordsState {}

class RecordsError extends RecordsState {
  final String message;

  const RecordsError({required this.message});

  @override
  List<Object?> get props => [message];
}
