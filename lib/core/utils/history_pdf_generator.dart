import 'dart:io';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../domain/entities/activity_record_entity.dart';
import '../../domain/entities/farm_entity.dart';
import '../constants/app_strings.dart';
import '../di/injection_container.dart';
import '../../data/datasources/remote/supabase_data_source.dart';
import 'history_pdf_builder.dart';

class HistoryPdfGenerator {
  static Future<pw.Font> _font(String path) async =>
      pw.Font.ttf(await rootBundle.load(path));

  static Future<void> generateAndShare({
    required FarmEntity farm,
    required List<ActivityRecordEntity> records,
  }) async {
    // One font for the whole document. The pdf package lays out each font run
    // as its own RTL paragraph, so a string that falls back to a second font
    // (Latin names, '/' in dates, '%') gets that run reversed and its spaces
    // eaten. Cairo covers Arabic, Latin, digits and punctuation, so nothing
    // splits and every run keeps its order.
    pw.Font fontRegular;
    pw.Font fontBold;
    try {
      fontRegular = await _font('assets/fonts/PdfFont-Regular.ttf');
      fontBold = await _font('assets/fonts/PdfFont-Bold.ttf');
    } catch (_) {
      fontRegular = await _font('assets/fonts/Cairo-Regular.ttf');
      fontBold = await _font('assets/fonts/Cairo-Bold.ttf');
    }
    const fallback = <pw.Font>[];

    final sharerName = sl<SupabaseDataSource>().currentAppUser?.displayName ?? '';
    final bytes = await HistoryPdfBuilder.build(
      farm: farm,
      records: records,
      sharerName: sharerName,
      fontRegular: fontRegular,
      fontBold: fontBold,
      fallback: fallback,
    );

    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/history_${DateTime.now().millisecondsSinceEpoch}.pdf');
    await file.writeAsBytes(bytes);

    await Share.shareXFiles(
      [XFile(file.path)],
      subject: '${AppStrings.navHistory} - ${farm.farmName}',
    );
  }
}
