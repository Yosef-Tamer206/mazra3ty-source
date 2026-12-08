import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/datasources/local/hive_service.dart';
import '../../data/datasources/remote/supabase_data_source.dart';
import '../../data/repositories/farm_repository_impl.dart';
import '../../data/repositories/financials_repository_impl.dart';
import '../../data/repositories/records_repository_impl.dart';
import '../../data/repositories/trader_repository_impl.dart';
import '../../domain/repositories/farm_repository.dart';
import '../../domain/repositories/financials_repository.dart';
import '../../domain/repositories/records_repository.dart';
import '../../domain/repositories/trader_repository.dart';
import '../../features/auth/cubit/auth_cubit.dart';
import '../../features/financials/cubit/collections_cubit.dart';
import '../../features/financials/cubit/outgoings_cubit.dart';
import '../../features/home/cubit/farm_cubit.dart';
import '../../features/records/cubit/records_cubit.dart';
import '../../features/traders/cubit/traders_cubit.dart';
import '../theme/theme_cubit.dart';

final sl = GetIt.instance;

Future<void> initDependencies() async {
  await HiveService.init();

  sl.registerLazySingleton<HiveService>(() => HiveService());
  sl.registerLazySingleton<ThemeCubit>(() => ThemeCubit(sl()));

  sl.registerLazySingleton<SupabaseClient>(() => Supabase.instance.client);
  sl.registerLazySingleton<SupabaseDataSource>(() => SupabaseDataSource(sl()));

  sl.registerLazySingleton<FarmRepository>(
    () => FarmRepositoryImpl(localDataSource: sl(), remote: sl()),
  );
  sl.registerLazySingleton<RecordsRepository>(
    () => RecordsRepositoryImpl(remote: sl()),
  );
  sl.registerLazySingleton<TraderRepository>(
    () => TraderRepositoryImpl(localDataSource: sl(), remote: sl(), recordsRepository: sl()),
  );
  sl.registerLazySingleton<FinancialsRepository>(
    () => FinancialsRepositoryImpl(remote: sl()),
  );

  sl.registerLazySingleton<AuthCubit>(
    () => AuthCubit(client: sl(), dataSource: sl()),
  );

  sl.registerFactory<FarmCubit>(
    () => FarmCubit(farmRepository: sl()),
  );
  sl.registerFactory<TradersCubit>(
    () => TradersCubit(traderRepository: sl(), farmRepository: sl()),
  );
  sl.registerFactory<RecordsCubit>(
    () => RecordsCubit(recordsRepository: sl(), farmRepository: sl()),
  );
  sl.registerFactory<CollectionsCubit>(
    () => CollectionsCubit(
      financialsRepository: sl(),
      farmRepository: sl(),
      traderRepository: sl(),
    ),
  );
  sl.registerFactory<OutgoingsCubit>(
    () => OutgoingsCubit(
      financialsRepository: sl(),
      farmRepository: sl(),
    ),
  );
}
