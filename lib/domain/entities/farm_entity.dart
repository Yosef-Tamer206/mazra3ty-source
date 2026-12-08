import 'package:equatable/equatable.dart';

class FarmEntity extends Equatable {
  final String id;
  final String farmName;
  final String ownerName;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isActive;

  final String? avatarPath;
  final String? coverPath;

  /// The user (uuid) who created the farm.
  final String ownerId;

  /// The signed-in user's role in this farm: 'owner', 'accountant' or 'viewer'.
  final String myRole;

  const FarmEntity({
    required this.id,
    required this.farmName,
    required this.ownerName,
    required this.createdAt,
    required this.updatedAt,
    this.isActive = true,
    this.avatarPath,
    this.coverPath,
    this.ownerId = '',
    this.myRole = 'owner',
  });

  FarmEntity copyWith({
    String? id,
    String? farmName,
    String? ownerName,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isActive,
    String? avatarPath,
    String? coverPath,
    String? ownerId,
    String? myRole,
  }) {
    return FarmEntity(
      id: id ?? this.id,
      farmName: farmName ?? this.farmName,
      ownerName: ownerName ?? this.ownerName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isActive: isActive ?? this.isActive,
      avatarPath: avatarPath ?? this.avatarPath,
      coverPath: coverPath ?? this.coverPath,
      ownerId: ownerId ?? this.ownerId,
      myRole: myRole ?? this.myRole,
    );
  }

  // The farm creator is the farm admin: full rights inside the farm.
  bool get isOwner => myRole == 'owner';
  bool get isMember => myRole == 'owner' || myRole == 'accountant';
  bool get canEdit => isMember;

  @override
  List<Object?> get props => [id, farmName, ownerName, createdAt, updatedAt, isActive, avatarPath, coverPath, ownerId, myRole];
}
