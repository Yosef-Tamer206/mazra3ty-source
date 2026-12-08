import 'package:equatable/equatable.dart';

class OutgoingEntity extends Equatable {
  final String id;
  final String farmId;
  final String title;
  final double amount;
  final String notes;
  final String? sourceCollectionId;
  final bool isAutomatic;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String createdBy;
  final String createdByName;

  const OutgoingEntity({
    required this.id,
    required this.farmId,
    required this.title,
    required this.amount,
    this.notes = '',
    this.sourceCollectionId,
    this.isAutomatic = false,
    required this.createdAt,
    required this.updatedAt,
    this.createdBy = '',
    this.createdByName = '',
  });

  OutgoingEntity copyWith({
    String? id,
    String? farmId,
    String? title,
    double? amount,
    String? notes,
    String? sourceCollectionId,
    bool? isAutomatic,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    String? createdByName,
  }) {
    return OutgoingEntity(
      id: id ?? this.id,
      farmId: farmId ?? this.farmId,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      notes: notes ?? this.notes,
      sourceCollectionId: sourceCollectionId ?? this.sourceCollectionId,
      isAutomatic: isAutomatic ?? this.isAutomatic,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      createdByName: createdByName ?? this.createdByName,
    );
  }

  @override
  List<Object?> get props => [
        id,
        farmId,
        title,
        amount,
        notes,
        sourceCollectionId,
        isAutomatic,
        createdAt,
        updatedAt,
        createdBy,
        createdByName,
      ];
}
