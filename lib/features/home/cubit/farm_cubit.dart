import '../../../core/di/injection_container.dart';
import '../../../data/datasources/remote/supabase_data_source.dart';
import '../../../domain/entities/farm_entity.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/utils/session_guard.dart';
import '../../../../domain/repositories/farm_repository.dart';
import 'farm_state.dart';
import '../../../core/utils/error_messages.dart';

class FarmCubit extends Cubit<FarmState> with SessionGuard<FarmState> {
  final FarmRepository farmRepository;

  FarmCubit({required this.farmRepository}) : super(FarmInitial());

  /// [silent] refetches without flipping the UI to its loading state, so a
  /// resume or a background refresh never blanks the farm name on screen.
  Future<void> loadFarm({bool silent = false}) async {
    final g = sessionGen;
    if (!silent || state is! FarmLoaded) emitIfCurrent(g, FarmLoading());
    try {
      final farm = await farmRepository.getActiveFarm();
      final allFarms = await farmRepository.getAllFarms();
      if (farm == null) {
        emitIfCurrent(g, FarmEmpty(allFarms: allFarms));
      } else {
        emitIfCurrent(g, FarmLoaded(farm: farm, allFarms: allFarms));
      }
    } catch (e) {
      // A failed quiet refresh keeps the farm already on screen.
      if (silent && state is FarmLoaded) return;
      emitIfCurrent(g, FarmError(message: friendlyErrorMessage(e)));
    }
  }

  Future<void> createOrSwitchFarm({
    required String farmName,
    required String ownerName,
    bool startNewCycle = false,
  }) async {
    final g = sessionGen;
    emitIfCurrent(g, FarmLoading());
    try {
      final farm = await farmRepository.createOrSwitchFarm(
        farmName: farmName,
        ownerName: ownerName,
        startNewCycle: startNewCycle,
      );
      final allFarms = await farmRepository.getAllFarms();
      emitIfCurrent(g, FarmLoaded(farm: farm, allFarms: allFarms));
    } catch (e) {
      emitIfCurrent(g, FarmError(message: friendlyErrorMessage(e)));
    }
  }

  Future<FarmEntity?> findExistingFarm(String farmName) async {
    try {
      return await farmRepository.findFarmByName(farmName);
    } catch (_) {
      return null;
    }
  }

  Future<void> updateActiveFarm({
    required String farmName,
    required String ownerName,
  }) async {
    final g = sessionGen;
    emitIfCurrent(g, FarmLoading());
    try {
      final active = await farmRepository.getActiveFarm();
      if (active != null) {
        final updated = active.copyWith(
          farmName: farmName.trim(),
          ownerName: ownerName.trim(),
          updatedAt: DateTime.now(),
        );
        await farmRepository.saveFarm(updated);
      }
      await loadFarm();
    } catch (e) {
      emitIfCurrent(g, FarmError(message: friendlyErrorMessage(e)));
    }
  }

  Future<void> updateFarmAvatar(String? avatarPath) async {
    final g = sessionGen;
    emitIfCurrent(g, FarmLoading());
    try {
      final active = await farmRepository.getActiveFarm();
      if (active != null) {
        final updated = active.copyWith(
          avatarPath: avatarPath,
          updatedAt: DateTime.now(),
        );
        await farmRepository.saveFarm(updated);
      }
      await loadFarm();
    } catch (e) {
      emitIfCurrent(g, FarmError(message: friendlyErrorMessage(e)));
    }
  }

  /// Changes (localPath given) or removes (null) the farm photo / cover.
  Future<void> setFarmImage({required bool cover, String? localPath}) async {
    final g = sessionGen;
    emitIfCurrent(g, FarmLoading());
    try {
      final active = await farmRepository.getActiveFarm();
      if (active != null) {
        await sl<SupabaseDataSource>()
            .setFarmImage(active.id, cover: cover, localPath: localPath);
      }
      await loadFarm();
    } catch (e) {
      emitIfCurrent(g, FarmError(message: friendlyErrorMessage(e)));
    }
  }

  Future<void> switchFarm(String farmId) async {
    final g = sessionGen;
    emitIfCurrent(g, FarmLoading());
    try {
      await farmRepository.switchFarm(farmId);
      await loadFarm();
    } catch (e) {
      emitIfCurrent(g, FarmError(message: friendlyErrorMessage(e)));
    }
  }

  Future<void> deleteFarm(String farmId) async {
    final g = sessionGen;
    emitIfCurrent(g, FarmLoading());
    try {
      await farmRepository.deleteFarm(farmId);
      await loadFarm();
    } catch (e) {
      emitIfCurrent(g, FarmError(message: friendlyErrorMessage(e)));
    }
  }
}
