import 'package:equatable/equatable.dart';
import '../../../domain/entities/collection_entity.dart';

abstract class CollectionsState extends Equatable {
  const CollectionsState();

  @override
  List<Object?> get props => [];
}

class CollectionsInitial extends CollectionsState {}

class CollectionsLoading extends CollectionsState {}

class CollectionsLoaded extends CollectionsState {
  final List<CollectionEntity> collections;
  final double totalCollections;
  final Map<String, double> traderRemainingMap;

  const CollectionsLoaded({
    required this.collections,
    required this.totalCollections,
    required this.traderRemainingMap,
  });

  @override
  List<Object?> get props => [collections, totalCollections, traderRemainingMap];
}

class CollectionsError extends CollectionsState {
  final String message;

  const CollectionsError({required this.message});

  @override
  List<Object?> get props => [message];
}
