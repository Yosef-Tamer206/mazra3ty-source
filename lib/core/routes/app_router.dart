import 'package:flutter/material.dart';
import '../../domain/entities/activity_record_entity.dart';
import '../../domain/entities/trader_entity.dart';
import '../../domain/entities/trader_transaction_entity.dart';
import '../../features/financials/presentation/screens/account_summary_screen.dart';
import '../../features/financials/presentation/screens/add_collection_screen.dart';
import '../../features/financials/presentation/screens/add_outgoing_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/admin/presentation/screens/admin_screen.dart';
import '../../features/home/presentation/screens/farm_setup_screen.dart';
import '../../features/home/presentation/screens/main_shell_screen.dart';
import '../../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../../features/records/presentation/screens/history_details_screen.dart';
import '../../features/traders/presentation/screens/add_trader_screen.dart';
import '../../features/traders/presentation/screens/calculation_result_screen.dart';
import '../../features/traders/presentation/screens/payment_screen.dart';
import '../../features/traders/presentation/screens/trader_accounts_screen.dart';
import '../../features/traders/presentation/screens/trader_details_screen.dart';
import '../constants/app_sizes.dart';
import '../constants/app_strings.dart';
import '../../features/auth/presentation/screens/reset_password_screen.dart';
import '../../features/profile/presentation/screens/member_profile_screen.dart';
import 'app_routes.dart';

abstract class AppRouter {
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case AppRoutes.onboarding:
        return _buildPageRoute(const OnboardingScreen(), settings);

      case AppRoutes.login:
        return _buildPageRoute(const LoginScreen(), settings);

      case AppRoutes.farmSetup:
        return _buildPageRoute(const FarmSetupScreen(), settings);

      case AppRoutes.admin:
        return _buildPageRoute(const AdminScreen(), settings);

      case AppRoutes.initial:
      case AppRoutes.home:
        return _buildPageRoute(const MainShellScreen(), settings);

      case AppRoutes.addTrader:
        final addTraderArgs = (settings.arguments as Map?) ?? const {};
        return _buildPageRoute(
          AddTraderScreen(
            initialName: addTraderArgs['initialName'] as String?,
            initialVehicle: addTraderArgs['initialVehicle'] as String?,
          ),
          settings,
        );

      case AppRoutes.traderAccounts:
        TraderEntity trader;
        TraderTransactionEntity? existingTransaction;
        bool isNewTraderFirstTransaction = false;
        bool isExistingTraderNewTransaction = false;
        bool isEditingExistingTransaction = false;
        String? previousRecordId;
        double? initialWeightKg;

        if (settings.arguments is TraderEntity) {
          trader = settings.arguments as TraderEntity;
          isExistingTraderNewTransaction = true;
        } else if (settings.arguments is Map<String, dynamic>) {
          final map = settings.arguments as Map<String, dynamic>;
          trader = map['trader'] as TraderEntity;
          existingTransaction = map['transaction'] as TraderTransactionEntity?;
          isNewTraderFirstTransaction =
              map['isNewTraderFirstTransaction'] as bool? ?? false;
          isExistingTraderNewTransaction =
              map['isExistingTraderNewTransaction'] as bool? ?? false;
          isEditingExistingTransaction =
              map['isEditingExistingTransaction'] as bool? ??
                  (existingTransaction != null);
          previousRecordId = map['previousRecordId'] as String?;
          initialWeightKg = (map['initialWeightKg'] as num?)?.toDouble();
          if (!isNewTraderFirstTransaction && !isEditingExistingTransaction) {
            isExistingTraderNewTransaction = true;
          }
        } else {
          throw Exception('Invalid arguments for traderAccounts route');
        }

        return _buildPageRoute(
          TraderAccountsScreen(
            trader: trader,
            existingTransaction: existingTransaction,
            isNewTraderFirstTransaction: isNewTraderFirstTransaction,
            isExistingTraderNewTransaction: isExistingTraderNewTransaction,
            isEditingExistingTransaction: isEditingExistingTransaction,
            previousRecordId: previousRecordId,
            initialWeightKg: initialWeightKg,
          ),
          settings,
        );

      case AppRoutes.calculationResult:
        final args = settings.arguments as Map<String, dynamic>;
        return _buildPageRoute(
          CalculationResultScreen(
            trader: args['trader'] as TraderEntity,
            vehicleNumber: args['vehicleNumber'] as String?,
            entries: args['entries'] as List<TraderAccountEntryEntity>,
            totalCages: args['totalCages'] as int,
            totalWeight: args['totalWeight'] as double,
            existingTransaction:
                args['existingTransaction'] as TraderTransactionEntity?,
            isNewTraderFirstTransaction:
                args['isNewTraderFirstTransaction'] as bool? ?? false,
            isExistingTraderNewTransaction:
                args['isExistingTraderNewTransaction'] as bool? ?? false,
            isEditingExistingTransaction:
                args['isEditingExistingTransaction'] as bool? ?? false,
            previousRecordId: args['previousRecordId'] as String?,
          ),
          settings,
        );

      case AppRoutes.payment:
        final args = settings.arguments as Map<String, dynamic>;
        return _buildPageRoute(
          PaymentScreen(
            trader: args['trader'] as TraderEntity,
            vehicleNumber: args['vehicleNumber'] as String?,
            entries: args['entries'] as List<TraderAccountEntryEntity>,
            totalCages: args['totalCages'] as int,
            totalWeight: args['totalWeight'] as double,
            cageWeight: args['cageWeight'] as double,
            netCageWeight: args['netCageWeight'] as double,
            netWeight: args['netWeight'] as double,
            pricePerKg: args['pricePerKg'] as double,
            totalAmount: args['totalAmount'] as double,
            existingTransaction:
                args['existingTransaction'] as TraderTransactionEntity?,
            isNewTraderFirstTransaction:
                args['isNewTraderFirstTransaction'] as bool? ?? false,
            isExistingTraderNewTransaction:
                args['isExistingTraderNewTransaction'] as bool? ?? false,
            isEditingExistingTransaction:
                args['isEditingExistingTransaction'] as bool? ?? false,
            previousRecordId: args['previousRecordId'] as String?,
          ),
          settings,
        );

      case AppRoutes.traderDetails:
        final trader = settings.arguments as TraderEntity;
        return _buildPageRoute(
          TraderDetailsScreen(trader: trader),
          settings,
        );

      case AppRoutes.historyDetails:
        final record = settings.arguments as ActivityRecordEntity;
        return _buildPageRoute(
          HistoryDetailsScreen(record: record),
          settings,
        );

      case AppRoutes.addCollection:
        final addCollectionArgs = (settings.arguments as Map?) ?? const {};
        return _buildPageRoute(
          AddCollectionScreen(
            initialAmount: (addCollectionArgs['initialAmount'] as num?)
                ?.toDouble(),
            initialTraderName: addCollectionArgs['initialTraderName'] as String?,
          ),
          settings,
        );

      case AppRoutes.addOutgoing:
        return _buildPageRoute(const AddOutgoingScreen(), settings);

      case AppRoutes.memberProfile:
        final args = (settings.arguments as Map?) ?? const {};
        return MaterialPageRoute(
          builder: (_) => MemberProfileScreen(
            farmId: (args['farmId'] as String?) ?? '',
            userId: (args['userId'] as String?) ?? '',
            name: (args['name'] as String?) ?? '',
          ),
        );
      case AppRoutes.resetPassword:
        return MaterialPageRoute(
          builder: (_) => const ResetPasswordScreen(),
        );
      case AppRoutes.accountSummary:
        return _buildPageRoute(const AccountSummaryScreen(), settings);

      default:
        return _buildPageRoute(
          _PlaceholderScreen(title: AppStrings.appTitle),
          settings,
        );
    }
  }

  static Route<dynamic> _buildPageRoute(Widget page, RouteSettings settings) {
    return PageRouteBuilder(
      settings: settings,
      transitionDuration: AppSizes.durationNormal,
      reverseTransitionDuration: AppSizes.durationFast,
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final isRtl = Directionality.of(context) == TextDirection.rtl;
        final slideOffset =
            isRtl ? const Offset(-0.12, 0.0) : const Offset(0.12, 0.0);

        final tween =
            Tween<Offset>(begin: slideOffset, end: Offset.zero).chain(
          CurveTween(curve: AppSizes.curveFast),
        );
        final fadeTween = Tween<double>(begin: 0.0, end: 1.0).chain(
          CurveTween(curve: Curves.easeOut),
        );

        return SlideTransition(
          position: animation.drive(tween),
          child: FadeTransition(
            opacity: animation.drive(fadeTween),
            child: child,
          ),
        );
      },
    );
  }
}

class _PlaceholderScreen extends StatelessWidget {
  final String title;

  const _PlaceholderScreen({required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
      ),
      body: Center(
        child: Text(
          title,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
      ),
    );
  }
}

