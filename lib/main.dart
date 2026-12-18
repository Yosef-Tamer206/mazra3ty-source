import 'features/auth/presentation/screens/reset_code_screen.dart';
import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'core/theme/app_palettes.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import 'core/config/supabase_config.dart';
import 'core/constants/app_constants.dart';
import 'core/constants/app_strings.dart';
import 'core/di/injection_container.dart' as di;
import 'core/routes/app_router.dart';
import 'core/routes/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_cubit.dart';
import 'shared/widgets/themed_rooster.dart';
import 'features/auth/cubit/auth_cubit.dart';
import 'features/auth/cubit/auth_state.dart';
import 'features/financials/cubit/collections_cubit.dart';
import 'features/financials/cubit/collections_state.dart';
import 'features/home/cubit/farm_state.dart';
import 'features/traders/cubit/traders_state.dart';
import 'features/financials/cubit/outgoings_cubit.dart';
import 'features/home/cubit/farm_cubit.dart';
import 'features/records/cubit/records_cubit.dart';
import 'features/auth/presentation/sign_out_handler.dart';
import 'features/traders/cubit/traders_cubit.dart';
import 'features/auth/presentation/screens/login_screen.dart';
import 'data/datasources/remote/supabase_data_source.dart';
import 'features/admin/presentation/screens/admin_screen.dart';
import 'features/home/presentation/screens/main_shell_screen.dart';
import 'features/onboarding/presentation/screens/onboarding_screen.dart';

import 'data/datasources/local/hive_service.dart';
import 'features/notifications/notification_service.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EasyLocalization.ensureInitialized();

  await Supabase.initialize(
    url: SupabaseConfig.url,
    anonKey: SupabaseConfig.anonKey,
  );

  await di.initDependencies();

  // Phone push is best effort and never blocks the app from opening.
  unawaited(NotificationService.init());

  _initRecoveryLinks();

  runApp(
    EasyLocalization(
      supportedLocales: const [Locale('ar'), Locale('en')],
      path: 'assets/translations',
      fallbackLocale: const Locale('ar'),
      startLocale: const Locale(AppConstants.defaultLocale),
      child: const Mazra3tyApp(),
    ),
  );
}

/// Watches for the password recovery link (com.yosef.mazra3ty2://reset).
/// The Supabase SDK turns that link into a recovery session (PKCE code
/// exchange) and announces it as a passwordRecovery event; this only opens
/// the in-app new-password screen when that happens.
void _initRecoveryLinks() {
  var recoveryLinkSeen = false;
  try {
    AppLinks().uriLinkStream.listen((uri) {
      if (uri.toString().startsWith('com.yosef.mazra3ty2://reset')) {
        recoveryLinkSeen = true;
      }
    });
  } catch (_) {
    // Deep links are best effort; the rest of the app works without them.
  }

  Supabase.instance.client.auth.onAuthStateChange.listen((data) {
    if (data.session == null) return;
    final isRecovery =
        data.event == AuthChangeEvent.passwordRecovery || recoveryLinkSeen;
    recoveryLinkSeen = false;
    if (isRecovery && !resetCodeInProgress) _openResetScreen();
  });
}

Future<void> _openResetScreen() async {
  // The navigator may not exist yet when the link launched a cold app.
  for (var i = 0; i < 40; i++) {
    final nav = appNavigatorKey.currentState;
    if (nav != null) {
      nav.pushNamed(AppRoutes.resetPassword);
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
}

class Mazra3tyApp extends StatelessWidget {
  const Mazra3tyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ThemeCubit>(create: (_) => di.sl<ThemeCubit>()),
        BlocProvider<AuthCubit>(create: (_) => di.sl<AuthCubit>()..checkSession()),
      ],
      child: const _UserScope(),
    );
  }
}

class _UserScope extends StatelessWidget {
  const _UserScope();

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<FarmCubit>(create: (_) => di.sl<FarmCubit>()),
        BlocProvider<TradersCubit>(create: (_) => di.sl<TradersCubit>()),
        BlocProvider<RecordsCubit>(create: (_) => di.sl<RecordsCubit>()),
        BlocProvider<CollectionsCubit>(
          create: (_) => di.sl<CollectionsCubit>(),
        ),
        BlocProvider<OutgoingsCubit>(create: (_) => di.sl<OutgoingsCubit>()),
      ],
      child: SignOutHandler(
        navigatorKey: appNavigatorKey,
        child: MultiBlocListener(
        listeners: [
          // A collection save can create/update/delete an automatic outgoing line,
          // so the outgoings list reloads quietly whenever collections finish loading.
          BlocListener<CollectionsCubit, CollectionsState>(
            listenWhen: (prev, cur) => cur is CollectionsLoaded,
            listener: (context, state) {
              final farm = context.read<FarmCubit>().state;
              if (farm is FarmLoaded) {
                context.read<OutgoingsCubit>().loadOutgoings(farm.farm.id, true);
              }
            },
          ),
          // Sales change what is still owed per trader, which the collections tab shows.
          BlocListener<TradersCubit, TradersState>(
            listenWhen: (prev, cur) => prev is TradersLoading && cur is TradersLoaded,
            listener: (context, state) {
              final farm = context.read<FarmCubit>().state;
              if (farm is FarmLoaded) {
                context.read<CollectionsCubit>().loadCollections(farm.farm.id, true);
              }
            },
          ),
        ],
        child: BlocBuilder<ThemeCubit, AppPalette>(
        builder: (context, palette) {
          return MaterialApp(
            title: AppStrings.appTitle,
            debugShowCheckedModeBanner: false,
            theme: palette.dark
                ? AppTheme.darkWith(palette.colors)
                : AppTheme.lightWith(palette.colors),
            themeMode: ThemeMode.light,
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            navigatorKey: appNavigatorKey,
            scaffoldMessengerKey: NotificationService.messengerKey,
            // Every screen is laid out for a phone. A very large system font
            // would break the fixed-height chrome, so the app follows the
            // phone's setting up to 1.3x and stops there.
            builder: (context, child) {
              final mq = MediaQuery.of(context);
              return MediaQuery(
                data: mq.copyWith(
                  textScaler: mq.textScaler.clamp(
                    minScaleFactor: 0.9,
                    maxScaleFactor: 1.3,
                  ),
                ),
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: const AppGate(),
            onGenerateRoute: AppRouter.onGenerateRoute,
          );
        },
        ),
        ),
      ),
    );
  }
}

/// Decides the first screen: onboarding -> login -> home.
class AppGate extends StatelessWidget {
  const AppGate({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, state) {
        if (state is AuthInitial || state is AuthLoading) {
          return const ThemedSplash();
        }
        if (!di.sl<HiveService>().hasCompletedOnboarding()) {
          return const OnboardingScreen();
        }
        if (state is AuthAuthenticated) {
          return const _SignedInGate();
        }
        return const LoginScreen();
      },
    );
  }
}

/// Sends an admin account straight to the admin console, everyone else to the
/// farm app.
class _SignedInGate extends StatefulWidget {
  const _SignedInGate();

  @override
  State<_SignedInGate> createState() => _SignedInGateState();
}

class _SignedInGateState extends State<_SignedInGate> {
  bool? _isAdmin;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    var isAdmin = false;
    try {
      isAdmin = await di.sl<SupabaseDataSource>().isCurrentUserAdmin();
    } catch (_) {
      isAdmin = false;
    }
    if (mounted) setState(() => _isAdmin = isAdmin);
  }

  @override
  Widget build(BuildContext context) {
    if (_isAdmin == null) {
      return const ThemedSplash();
    }
    return _isAdmin! ? const AdminScreen() : const MainShellScreen();
  }
}
