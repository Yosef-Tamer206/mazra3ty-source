import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../traders/cubit/traders_cubit.dart';
import '../../traders/cubit/traders_state.dart';
import '../domain/voice_intent.dart';
import 'voice_actions.dart';
import 'voice_entry.dart';

/// The mic in the green header. Drop this into AppCustomAppBar's actions and
/// every tab gets it, because every tab uses that app bar.
class VoiceHeaderAction extends StatelessWidget {
  /// A screen that fills its own fields (the trader account screen) passes a
  /// handler here instead of letting the intent open another form.
  final void Function(VoiceIntent)? onIntent;

  /// The trader whose screen this is, when the mic sits inside one.
  final VoiceTrader? contextTrader;

  const VoiceHeaderAction({super.key, this.onIntent, this.contextTrader});

  @override
  Widget build(BuildContext context) {
    return VoiceEntry(
      traders: () {
        final state = context.read<TradersCubit>().state;
        if (state is TradersLoaded) {
          return [
            for (var i = 0; i < state.traders.length; i++)
              VoiceTrader(
                id: state.traders[i].id,
                name: state.traders[i].name,
                // The list position is what the cards show; pass the real
                // display number instead if the app keeps one.
                displayNumber: i + 1,
              ),
          ];
        }
        return const <VoiceTrader>[];
      },
      contextTrader: contextTrader,
      onIntent: (intent) async {
        final handler = onIntent;
        if (handler != null) {
          handler(intent);
          return;
        }
        await VoiceActions.handle(context, intent);
      },
    );
  }
}
