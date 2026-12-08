import '../entities/app_user.dart';
import '../entities/farm_cycle.dart';
import '../entities/farm_entity.dart';

abstract class FarmRepository {
  Future<FarmEntity?> getActiveFarm();
  Future<List<FarmEntity>> getAllFarms();
  Future<void> saveFarm(FarmEntity farm);
  Future<FarmEntity> createOrSwitchFarm({
    required String farmName,
    required String ownerName,
    bool startNewCycle = false,
  });

  /// A farm I belong to with this name (case-insensitive), or null.
  Future<FarmEntity?> findFarmByName(String farmName);
  Future<List<FarmCycle>> getFarmCycles(String farmId);
  Future<void> switchFarm(String farmId);
  Future<void> deleteFarm(String farmId);

  /// Members of a farm (owner + accountants), for the owner’s management UI.
  Future<List<FarmMemberInfo>> getFarmMembers(String farmId);

  /// Owner adds an accountant by their sequential app id (1, 2, 3...).
  /// Throws an Exception with a user-readable message when the id is unknown,
  /// is the owner themselves, or is already a member.
  Future<FarmMemberInfo> addAccountantByDisplayId(String farmId, int displayId);
  Future<void> removeAccountant(String farmId, String userId);
}
