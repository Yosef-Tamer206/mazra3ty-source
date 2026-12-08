import '../../core/constants/app_strings.dart';
import '../../core/utils/app_exception.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/farm_cycle.dart';
import '../../domain/entities/farm_entity.dart';
import '../../domain/repositories/farm_repository.dart';
import '../datasources/local/hive_service.dart';
import '../datasources/remote/supabase_data_source.dart';

class FarmRepositoryImpl implements FarmRepository {
  final HiveService localDataSource;
  final SupabaseDataSource remote;

  FarmRepositoryImpl({required this.localDataSource, required this.remote});

  static const String _activeFarmKey = 'active_farm_id';

  Map<String, String> get _memberships => remote.currentAppUser?.memberships ?? const {};

  @override
  Future<FarmEntity?> getActiveFarm() async {
    final farms = await getAllFarms();
    if (farms.isEmpty) return null;

    // Prefer farms the user belongs to; viewer farms come last.
    final memberFarms = farms.where((f) => f.isMember).toList();
    final pool = memberFarms.isNotEmpty ? memberFarms : farms;

    final savedId = localDataSource.settingsBox.get(_activeFarmKey) as String?;
    if (savedId != null) {
      for (final f in pool) {
        if (f.id == savedId) return f;
      }
    }
    final first = pool.first;
    await switchFarm(first.id);
    return first;
  }

  @override
  Future<List<FarmEntity>> getAllFarms() async {
    final uid = remote.byUserId;
    return remote.getAllFarms(uid, _memberships);
  }

  @override
  Future<void> saveFarm(FarmEntity farm) async {
    await remote.updateFarm(farm);
  }

  @override
  Future<FarmEntity> createOrSwitchFarm({
    required String farmName,
    required String ownerName,
    bool startNewCycle = false,
  }) async {
    final trimmed = farmName.trim();
    final uid = remote.byUserId;

    // Same name as a farm I belong to: it is the same farm. With a confirmed
    // new cycle, archive the old data first, then continue on that farm.
    final existing = await findFarmByName(trimmed);
    if (existing != null) {
      if (startNewCycle) {
        await remote.startNewFarmCycle(existing.id);
      }
      await switchFarm(existing.id);
      return existing;
    }

    final farm = await remote.createFarm(
      name: trimmed,
      ownerName: ownerName.trim(),
      ownerId: uid,
    );
    // Refresh the cached memberships so the new farm shows as 'owner'.
    final user = remote.currentAppUser;
    if (user != null) {
      final updated = Map<String, String>.from(user.memberships)
        ..[farm.id] = 'owner';
      remote.currentAppUser = user.copyWith(memberships: updated);
    }
    await switchFarm(farm.id);
    return farm;
  }

  @override
  Future<FarmEntity?> findFarmByName(String farmName) async {
    final trimmed = farmName.trim().toLowerCase();
    final farms = await getAllFarms();
    for (final f in farms) {
      if (f.isMember && f.farmName.trim().toLowerCase() == trimmed) return f;
    }
    return null;
  }

  @override
  Future<List<FarmCycle>> getFarmCycles(String farmId) =>
      remote.getFarmCycles(farmId);

  @override
  Future<void> switchFarm(String farmId) async {
    await localDataSource.settingsBox.put(_activeFarmKey, farmId);
  }

  @override
  Future<void> deleteFarm(String farmId) async {
    await remote.deleteFarm(farmId);
    final savedId = localDataSource.settingsBox.get(_activeFarmKey) as String?;
    if (savedId == farmId) {
      await localDataSource.settingsBox.delete(_activeFarmKey);
    }
    final user = remote.currentAppUser;
    if (user != null && user.memberships.containsKey(farmId)) {
      final updated = Map<String, String>.from(user.memberships)..remove(farmId);
      remote.currentAppUser = user.copyWith(memberships: updated);
    }
  }

  @override
  Future<List<FarmMemberInfo>> getFarmMembers(String farmId) {
    return remote.getFarmMembers(farmId);
  }

  @override
  Future<FarmMemberInfo> addAccountantByDisplayId(String farmId, int displayId) async {
    final profile = await remote.findProfileByDisplayId(displayId);
    if (profile == null) {
      throw AppException(AppStrings.errorNoAccountWithNumber);
    }
    final userId = profile['id'] as String;
    if (userId == remote.byUserId) {
      throw AppException(AppStrings.errorCannotAddSelf);
    }
    final members = await remote.getFarmMembers(farmId);
    for (final m in members) {
      if (m.userId == userId) {
        throw AppException(AppStrings.errorAlreadyMember);
      }
    }
    await remote.addMemberByUserId(
      farmId: farmId,
      userId: userId,
      addedBy: remote.byUserId,
    );
    return FarmMemberInfo(
      userId: userId,
      displayId: displayId,
      displayName: (profile['display_name'] as String?) ?? '',
      role: 'accountant',
    );
  }

  @override
  Future<void> removeAccountant(String farmId, String userId) {
    return remote.removeMember(farmId: farmId, userId: userId);
  }
}
