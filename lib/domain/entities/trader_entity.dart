import 'package:equatable/equatable.dart';

class TraderEntity extends Equatable {
  final String id;
  final String farmId;
  final String name;
  final String vehicleNumber;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String createdBy;
  final String createdByName;

  const TraderEntity({
    required this.id,
    required this.farmId,
    required this.name,
    required this.vehicleNumber,
    required this.createdAt,
    required this.updatedAt,
    this.createdBy = '',
    this.createdByName = '',
  });

  TraderEntity copyWith({
    String? id,
    String? farmId,
    String? name,
    String? vehicleNumber,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    String? createdByName,
  }) {
    return TraderEntity(
      id: id ?? this.id,
      farmId: farmId ?? this.farmId,
      name: name ?? this.name,
      vehicleNumber: vehicleNumber ?? this.vehicleNumber,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      createdByName: createdByName ?? this.createdByName,
    );
  }

  @override
  List<Object?> get props => [id, farmId, name, vehicleNumber, createdAt, updatedAt, createdBy, createdByName];
}
