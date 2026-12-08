import 'package:equatable/equatable.dart';
import '../../../domain/entities/outgoing_entity.dart';

abstract class OutgoingsState extends Equatable {
  const OutgoingsState();

  @override
  List<Object?> get props => [];
}

class OutgoingsInitial extends OutgoingsState {}

class OutgoingsLoading extends OutgoingsState {}

class OutgoingsLoaded extends OutgoingsState {
  final List<OutgoingEntity> outgoings;
  final double totalOutgoings;
  final String sessionNote;

  const OutgoingsLoaded({
    required this.outgoings,
    required this.totalOutgoings,
    this.sessionNote = '',
  });

  @override
  List<Object?> get props => [outgoings, totalOutgoings, sessionNote];
}

class OutgoingsError extends OutgoingsState {
  final String message;

  const OutgoingsError({required this.message});

  @override
  List<Object?> get props => [message];
}
