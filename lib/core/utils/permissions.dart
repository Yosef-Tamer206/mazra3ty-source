import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/auth/cubit/auth_cubit.dart';
import '../../features/auth/cubit/auth_state.dart';
import '../../features/home/cubit/farm_cubit.dart';
import '../../features/home/cubit/farm_state.dart';

/// UI-side permission helpers. The real enforcement is the Supabase RLS;
/// these helpers only hide controls the user is not allowed to use.
class AppPermissions {
  static String myUserId(BuildContext context) {
    final s = context.read<AuthCubit>().state;
    return s is AuthAuthenticated ? s.user.id : '';
  }

  /// Owner or accountant of the active farm can add new content.
  static bool canEditFarm(BuildContext context) {
    final s = context.read<FarmCubit>().state;
    return s is FarmLoaded && s.farm.canEdit;
  }

  /// Owner can modify everything; an accountant only their own records.
  static bool canModifyRecord(BuildContext context, String createdBy) {
    final s = context.read<FarmCubit>().state;
    if (s is! FarmLoaded) return false;
    if (s.farm.isOwner) return true;
    if (!s.farm.isMember) return false;
    final uid = myUserId(context);
    return createdBy.isNotEmpty && createdBy == uid;
  }
}
