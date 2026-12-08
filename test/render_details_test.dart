import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:mazra3ty/core/theme/app_theme.dart';
import 'package:mazra3ty/domain/entities/activity_record_entity.dart';
import 'package:mazra3ty/domain/repositories/farm_repository.dart';
import 'package:mazra3ty/domain/repositories/records_repository.dart';
import 'package:mazra3ty/domain/repositories/trader_repository.dart';
import 'package:mazra3ty/features/records/cubit/records_cubit.dart';
import 'package:mazra3ty/features/records/presentation/screens/history_details_screen.dart';
import 'package:mazra3ty/features/traders/cubit/traders_cubit.dart';

class _AnyFarm implements FarmRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AnyRecords implements RecordsRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AnyTraders implements TraderRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _loadCairo() async {
  final bytes = File('/tmp/Cairo.ttf').readAsBytesSync();
  final loader = FontLoader('Cairo')
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  testWidgets('render history details', (tester) async {
    await _loadCairo();

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final record = ActivityRecordEntity(
      id: 'r1',
      farmId: 'f1',
      farmName: 'مزرعة التجربة',
      relatedTraderId: 't1',
      operationType: OperationType.enterAccounts,
      title: 'تاجر تجريبي',
      financialImpact: 146362,
      createdAt: DateTime(2026, 12, 8, 5, 41),
      isEdited: true,
      transactionSnapshot: {
        'traderName': 'تاجر تجريبي',
        'vehicleNumber': '1234',
        'totalCages': 68,
        'totalWeight': 2924.4,
        'cageWeight': 8.29,
        'netCageWeight': 563.72,
        'netWeight': 2360.68,
        'pricePerKg': 62.0,
        'totalAmount': 146362.0,
        'receivedAmount': 100000.0,
        'cashAmount': 100000.0,
        'walletAmount': 0.0,
        'instapayAmount': 0.0,
        'isEdited': true,
        'entries': [
          {'cageCount': 5, 'weight': 219.7},
          {'cageCount': 5, 'weight': 218.1},
          {'cageCount': 4, 'weight': 177.5},
        ],
      },
    );

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<RecordsCubit>(
            create: (_) => RecordsCubit(
              recordsRepository: _AnyRecords(),
              farmRepository: _AnyFarm(),
            ),
          ),
          BlocProvider<TradersCubit>(
            create: (_) => TradersCubit(
              traderRepository: _AnyTraders(),
              farmRepository: _AnyFarm(),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: HistoryDetailsScreen(record: record),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/details.png'),
    );
  });
}
