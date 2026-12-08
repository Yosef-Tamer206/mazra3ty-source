import 'package:equatable/equatable.dart';

/// A signed-in app user (accountant or farm owner).
class AppUser extends Equatable {
  final String id; // auth user uuid
  final int displayId; // sequential numeric id shown in the app (1, 2, 3...)
  final String displayName;
  final String email;
  final String? avatarUrl;
  final String phone;

  /// farmId -> role ('owner' or 'accountant')
  final Map<String, String> memberships;

  const AppUser({
    required this.id,
    required this.displayId,
    required this.displayName,
    required this.email,
    this.avatarUrl,
    this.phone = '',
    this.memberships = const {},
  });

  String? roleInFarm(String farmId) => memberships[farmId];

  bool get isInAnyFarm => memberships.isNotEmpty;

  AppUser copyWith({
    String? id,
    int? displayId,
    String? displayName,
    String? email,
    String? avatarUrl,
    String? phone,
    Map<String, String>? memberships,
  }) {
    return AppUser(
      id: id ?? this.id,
      displayId: displayId ?? this.displayId,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      phone: phone ?? this.phone,
      memberships: memberships ?? this.memberships,
    );
  }

  @override
  List<Object?> get props => [id, displayId, displayName, email, avatarUrl, phone, memberships];
}

/// A member of a farm as shown in the owner’s member management UI.
class FarmMemberInfo extends Equatable {
  final String userId;
  final int displayId;
  final String displayName;
  final String role; // 'owner' | 'accountant'

  const FarmMemberInfo({
    required this.userId,
    required this.displayId,
    required this.displayName,
    required this.role,
  });

  @override
  List<Object?> get props => [userId, displayId, displayName, role];
}
