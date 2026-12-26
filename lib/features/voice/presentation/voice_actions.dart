import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/routes/app_routes.dart';
import '../../traders/cubit/traders_cubit.dart';
import '../../traders/cubit/traders_state.dart';
import '../domain/voice_intent.dart';
import 'shell_tabs.dart';

/// Turns a confirmed intent into the app's own screens.
///
/// Stage 1 never writes to Supabase from here: it opens the existing form,
/// prefilled, so the normal validation runs and the user still presses the
/// app's own save button.
class VoiceActions {
  VoiceActions._();

  static Future<void> handle(BuildContext context, VoiceIntent intent) async {
    switch (intent.type) {
      case VoiceIntentType.navigate:
        _navigate(context, intent.target);
        return;

      case VoiceIntentType.openTrader:
        _openTrader(context, intent);
        return;

      case VoiceIntentType.addTrader:
        Navigator.pushNamed(
          context,
          AppRoutes.addTrader,
          arguments: {
            'initialName': intent.traderName,
            'initialVehicle': intent.vehicleNumber,
          },
        );
        return;

      case VoiceIntentType.addWeight:
        _openWeightForm(context, intent);
        return;

      case VoiceIntentType.addCollection:
        Navigator.pushNamed(
          context,
          AppRoutes.addCollection,
          arguments: {
            'initialAmount': intent.amount,
            'traderId': intent.traderId,
            // The collection form takes the trader by name, so the spoken name
            // has to travel with the amount.
            'initialTraderName': intent.traderName,
          },
        );
        return;

      case VoiceIntentType.setRow:
        // Handled by the screen that owns the row; nothing to route to.
        return;

      case VoiceIntentType.addOutgoing:
      case VoiceIntentType.unsupported:
      case VoiceIntentType.unknown:
        return;
    }
  }

  static void _navigate(BuildContext context, VoiceTarget? target) {
    switch (target) {
      case VoiceTarget.home:
      case VoiceTarget.traders:
        ShellTabs.open(ShellTabs.home);
      case VoiceTarget.outgoings:
        ShellTabs.open(ShellTabs.outgoings);
      case VoiceTarget.collections:
        ShellTabs.open(ShellTabs.collections);
      case VoiceTarget.history:
        ShellTabs.open(ShellTabs.history);
      case VoiceTarget.profile:
        ShellTabs.open(ShellTabs.profile);
      case VoiceTarget.addTrader:
        Navigator.pushNamed(context, AppRoutes.addTrader);
      case VoiceTarget.addCollection:
        Navigator.pushNamed(context, AppRoutes.addCollection);
      case VoiceTarget.addWeight:
        ShellTabs.open(ShellTabs.home);
      case VoiceTarget.addOutgoing:
        Navigator.pushNamed(context, AppRoutes.addOutgoing);
      case null:
        break;
    }
  }

  static void _openTrader(BuildContext context, VoiceIntent intent) {
    final state = context.read<TradersCubit>().state;
    if (state is! TradersLoaded) {
      ShellTabs.open(ShellTabs.home);
      return;
    }
    final match = state.traders.where((t) => t.id == intent.traderId);
    if (match.isEmpty) {
      ShellTabs.open(ShellTabs.home);
      return;
    }
    Navigator.pushNamed(
      context,
      AppRoutes.traderDetails,
      arguments: match.first,
    );
  }

  static void _openWeightForm(BuildContext context, VoiceIntent intent) {
    final state = context.read<TradersCubit>().state;
    if (state is! TradersLoaded || intent.traderId == null) return;
    final match = state.traders.where((t) => t.id == intent.traderId);
    if (match.isEmpty) return;
    Navigator.pushNamed(
      context,
      AppRoutes.traderAccounts,
      arguments: {
        'trader': match.first,
        'isExistingTraderNewTransaction': true,
        'initialWeightKg': intent.weightKg,
      },
    );
  }
}
