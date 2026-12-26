import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../shared/widgets/app_bottom_navigation.dart';
import '../../../financials/cubit/collections_cubit.dart';
import '../../../financials/cubit/outgoings_cubit.dart';
import '../../../financials/presentation/screens/collections_screen.dart';
import '../../../financials/presentation/screens/outgoings_screen.dart';
import '../../../profile/presentation/screens/profile_screen.dart';
import '../../../records/cubit/records_cubit.dart';
import '../../../records/presentation/screens/history_screen.dart';
import '../../../traders/cubit/traders_cubit.dart';
import '../../cubit/farm_cubit.dart';
import '../../cubit/farm_state.dart';
import '../../../voice/presentation/shell_tabs.dart';
import 'home_screen.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen>
    with WidgetsBindingObserver {
  int _currentIndex = 0;
  final List<int> _tabHistory = [0];
  String? _loadedFarmId;

  @override
  void initState() {
    super.initState();
    ShellTabs.request.addListener(_onVoiceTab);
    WidgetsBinding.instance.addObserver(this);
    _refreshData();
  }

  /// A spoken command can ask for a tab from any screen; the shell is the only
  /// thing that can actually switch it.
  void _onVoiceTab() {
    final index = ShellTabs.request.value;
    if (index == null || !mounted) return;
    _onTabSelected(index);
    ShellTabs.consume();
  }

  @override
  void dispose() {
    ShellTabs.request.removeListener(_onVoiceTab);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back to the app re-checks the farm list, so a farm the user was
    // removed from disappears instead of staying on screen with stale data.
    if (state == AppLifecycleState.resumed) _refreshData(silent: true);
  }

  void _refreshData({bool silent = false}) async {
    final farmCubit = context.read<FarmCubit>();
    await farmCubit.loadFarm(silent: silent);
    final state = farmCubit.state;
    final farmId = state is FarmLoaded ? state.farm.id : '';
    final farmChanged = farmId != _loadedFarmId;
    _loadedFarmId = farmId;

    if (mounted) {
      // A resume only refetches when the active farm actually changed; tab
      // switches and plain resumes keep what is already loaded.
      if (farmChanged) {
        context.read<TradersCubit>().loadTraders(farmId);
        context.read<RecordsCubit>().loadRecords();
        context.read<CollectionsCubit>().loadCollections(farmId);
        context.read<OutgoingsCubit>().loadOutgoings(farmId);
      }
    }
  }

  void _onTabSelected(int index) {
    if (_currentIndex != index) {
      setState(() {
        _currentIndex = index;
        if (_tabHistory.isEmpty || _tabHistory.last != index) {
          _tabHistory.add(index);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = [
      const HomeScreen(),
      const OutgoingsScreen(),
      CollectionsScreen(
        onGoToOutgoings: () => _onTabSelected(1),
      ),
      const HistoryScreen(),
      const ProfileScreen(),
    ];

    return PopScope(
      canPop: _tabHistory.length <= 1,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_tabHistory.length > 1) {
          setState(() {
            _tabHistory.removeLast();
            _currentIndex = _tabHistory.last;
          });
        }
      },
      child: Scaffold(
        body: IndexedStack(
          index: _currentIndex,
          children: screens,
        ),
        bottomNavigationBar: AppBottomNavigation(
          currentIndex: _currentIndex,
          onTap: _onTabSelected,
        ),
      ),
    );
  }
}
