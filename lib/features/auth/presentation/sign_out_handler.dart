import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/routes/app_routes.dart';
import '../../financials/cubit/collections_cubit.dart';
import '../../financials/cubit/collections_state.dart';
import '../../financials/cubit/outgoings_cubit.dart';
import '../../financials/cubit/outgoings_state.dart';
import '../../home/cubit/farm_cubit.dart';
import '../../home/cubit/farm_state.dart';
import '../../records/cubit/records_cubit.dart';
import '../../records/cubit/records_state.dart';
import '../../traders/cubit/traders_cubit.dart';
import '../../traders/cubit/traders_state.dart';
import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';

/// When the user signs out: go to the login screen right away from wherever
/// they are, and drop the old account's rows from memory at once, ignoring any
/// request of theirs that is still running. Nothing here waits on the network.
class SignOutHandler extends StatelessWidget {
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  const SignOutHandler({super.key, required this.navigatorKey, required this.child});

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthCubit, AuthState>(
      listenWhen: (prev, cur) =>
          prev is AuthAuthenticated && cur is AuthUnauthenticated,
      listener: (context, state) {
        navigatorKey.currentState
            ?.pushNamedAndRemoveUntil(AppRoutes.login, (r) => false);
        context.read<FarmCubit>().resetSession(FarmInitial());
        context.read<TradersCubit>().resetSession(TradersInitial());
        context.read<RecordsCubit>().resetSession(RecordsInitial());
        context.read<CollectionsCubit>().resetSession(CollectionsInitial());
        context.read<OutgoingsCubit>().resetSession(OutgoingsInitial());
      },
      child: child,
    );
  }
}
