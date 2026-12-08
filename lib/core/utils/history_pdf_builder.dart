import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/entities/activity_record_entity.dart';
import '../../domain/entities/farm_entity.dart';
import '../constants/app_constants.dart';
import '../constants/app_strings.dart';

/// Pure PDF builder for the history export (no Flutter / platform deps).
class HistoryPdfBuilder {
  static final NumberFormat _numFmt = NumberFormat('#,##0', 'en');

  /// The same characters the screens show, in the order the screens end up
  /// drawing them. Flutter reorders the numeric groups of an Arabic-Indic date
  /// right to left, so the app turns "2026/12/08 05:41 ص" into 08/12/2026 on
  /// screen. The pdf package keeps the groups in the order it is handed, so the
  /// export asks for that order directly instead of relying on the reorder.
  static final DateFormat _dateFmt =
      DateFormat('dd/MM/yyyy hh:mm a', AppConstants.defaultLocale);

  static String _date(DateTime d) => _dateFmt.format(d);
  static final NumberFormat _weightFmt = NumberFormat('#,##0.######', 'en');

  /// Money as a whole value with thousands separators. Cut to whole pounds (not
  /// rounded) so the PDF shows the same figure as the app screens.
  /// The pdf package runs its own bidi pass over RTL text, so Latin runs are
  /// already laid out left to right. Pre-reversing them here used to double the
  /// reversal and scramble every Latin word and number in the export. This is
  /// now a pass-through; keep the call sites so the intent stays visible.
  static String _fx(String s) => s;

  static String _n(num v) => _numFmt.format(v.truncate());

  static Future<Uint8List> build({
    required FarmEntity farm,
    required List<ActivityRecordEntity> records,
    required String sharerName,
    required pw.Font fontRegular,
    required pw.Font fontBold,
    List<pw.Font> fallback = const [],
  }) async {
    final pdf = pw.Document();

    final theme = pw.ThemeData.withFont(
      base: fontRegular,
      bold: fontBold,
    ).copyWith(defaultTextStyle: pw.TextStyle(font: fontRegular, fontFallback: fallback));

    final sortedRecords = List<ActivityRecordEntity>.from(records)
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    final generationDateStr = _date(DateTime.now());

    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        textDirection: pw.TextDirection.rtl,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        header: (context) {
          return pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 12),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.grey300, width: 1),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      '${AppStrings.farmLabel}: ${_fx(farm.farmName)}',
                      style: pw.TextStyle(
                        font: fontBold,
                        fontSize: 16,
                        color: PdfColors.green900,
                      ),
                    ),
                    if (sharerName.isNotEmpty) ...[
                      pw.SizedBox(height: 2),
                      pw.Text(
                        '${AppStrings.sharedByLabel}: ${_fx(sharerName)}',
                        style: pw.TextStyle(
                          font: fontRegular,
                          fontSize: 11,
                          color: PdfColors.grey700,
                        ),
                      ),
                    ],
                    if (farm.ownerName.isNotEmpty) ...[
                      pw.SizedBox(height: 2),
                      pw.Text(
                        '${AppStrings.ownerNameLabel}: ${_fx(farm.ownerName)}',
                        style: pw.TextStyle(
                          font: fontRegular,
                          fontSize: 11,
                          color: PdfColors.grey700,
                        ),
                      ),
                    ],
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      AppStrings.navHistory,
                      style: pw.TextStyle(
                        font: fontBold,
                        fontSize: 14,
                        color: PdfColors.black,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'تاريخ الإنشاء: $generationDateStr',
                      style: pw.TextStyle(
                        font: fontRegular,
                        fontSize: 9,
                        color: PdfColors.grey600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
        footer: (context) {
          return pw.Container(
            padding: const pw.EdgeInsets.only(top: 8),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(color: PdfColors.grey300, width: 1),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  AppStrings.appTitle,
                  style: pw.TextStyle(
                    font: fontRegular,
                    fontSize: 9,
                    color: PdfColors.grey600,
                  ),
                ),
                // Separate words with fixed gaps: the PDF bidi pass drops the plain
                // space between an Arabic word and a number.
                pw.Row(
                  // Row lays out left to right, so list the parts in reverse.
                  children: [
                    for (final part in [
                      '${context.pagesCount}',
                      'من',
                      '${context.pageNumber}',
                      'صفحة',
                    ]) ...[
                      pw.Text(
                        part,
                        textDirection: pw.TextDirection.rtl,
                        style: pw.TextStyle(
                          font: fontRegular,
                          fontSize: 9,
                          color: PdfColors.grey600,
                        ),
                      ),
                      pw.SizedBox(width: 5),
                    ],
                  ],
                ),
              ],
            ),
          );
        },
        build: (context) {
          if (sortedRecords.isEmpty) {
            return [
              pw.Center(
                child: pw.Padding(
                  padding: const pw.EdgeInsets.all(32),
                  child: pw.Text(
                    AppStrings.noDataAvailable,
                    style: pw.TextStyle(font: fontRegular, fontSize: 14),
                  ),
                ),
              ),
            ];
          }

          return [
            pw.SizedBox(height: 12),
            ...sortedRecords.map((record) => buildRecordCard(record, fontRegular, fontBold)),
          ];
        },
      ),
    );

    return pdf.save();
  }

  static pw.Widget buildRecordCard(
    ActivityRecordEntity record,
    pw.Font fontRegular,
    pw.Font fontBold,
  ) {
    final isDailySettlement = record.operationType == OperationType.dailySettlement;
    final snap = record.transactionSnapshot;
    final dateStr = _date(record.createdAt);

    final lines = isDailySettlement
        ? ((snap?['collections'] as List?)?.length ?? 0) + ((snap?['outgoings'] as List?)?.length ?? 0)
        : 0;
    final card = pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 12),
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: PdfColors.grey300, width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                _fx(record.title),
                style: pw.TextStyle(
                  font: fontBold,
                  fontSize: 12,
                  color: isDailySettlement ? PdfColors.blue900 : PdfColors.green900,
                ),
              ),
              pw.Text(
                dateStr,
                style: pw.TextStyle(
                  font: fontRegular,
                  fontSize: 9,
                  color: PdfColors.grey600,
                ),
              ),
            ],
          ),
          if (record.createdByName.isNotEmpty) ...[
            pw.SizedBox(height: 3),
            pw.Text(
              '${AppStrings.addedBy}: ${_fx(record.createdByName)}',
              style: pw.TextStyle(
                font: fontRegular,
                fontSize: 8,
                color: PdfColors.grey600,
              ),
            ),
          ],
          pw.SizedBox(height: 6),
          if (isDailySettlement) ...[
            _buildDailySettlementPdfDetails(snap, fontRegular, fontBold),
          ] else ...[
            _buildTransactionPdfDetails(snap, record, fontRegular, fontBold),
          ],
        ],
      ),
    );
    // Keep each record card on one page (Stack cannot be split by MultiPage).
    // Very long settlements (more than ~30 lines) are allowed to span pages.
    return lines > 30 ? card : pw.Stack(children: [card]);
  }

  static pw.Widget _buildDailySettlementPdfDetails(
    Map<dynamic, dynamic>? snap,
    pw.Font fontRegular,
    pw.Font fontBold,
  ) {
    if (snap == null) return pw.SizedBox.shrink();

    final collections = (snap['collections'] as List?)?.cast<Map>() ?? [];
    final outgoings = (snap['outgoings'] as List?)?.cast<Map>() ?? [];
    final totalCollections = (snap['totalCollections'] as num?)?.toDouble() ?? 0.0;
    final totalOutgoings = (snap['totalOutgoings'] as num?)?.toDouble() ?? 0.0;
    final netAmount = (snap['netAmount'] as num?)?.toDouble() ?? (totalCollections - totalOutgoings);

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'إجمالي التحصيل: ${_n(totalCollections)} ${AppStrings.currencyEGP}',
              style: pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.green800),
            ),
            pw.Text(
              'إجمالي الخوارج: ${_n(totalOutgoings)} ${AppStrings.currencyEGP}',
              style: pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.red800),
            ),
            pw.Text(
              'الصافي: ${_n(netAmount)} ${AppStrings.currencyEGP}',
              style: pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.blue800),
            ),
          ],
        ),
        if (collections.isNotEmpty) ...[
          pw.SizedBox(height: 6),
          pw.Text('التحصيلات:', style: pw.TextStyle(font: fontBold, fontSize: 9, color: PdfColors.grey800)),
          pw.SizedBox(height: 2),
          ...collections.map((c) {
            final trader = c['traderName'] ?? '-';
            final before = ((c['amount'] as num?)?.toDouble() ?? 0.0).truncateToDouble();
            final remaining = ((c['remaining'] as num?)?.toDouble() ?? 0.0).truncateToDouble();
            final total = before + remaining;
            final methodRaw = (c['remainingPaymentMethod'] ?? c['paymentMethod'])?.toString().trim() ?? '';
            final method = methodRaw.isEmpty || methodRaw == 'null' ? '' : ' - $methodRaw';
            return pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 1),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('• ${_fx('$trader$method')}', style: pw.TextStyle(font: fontRegular, fontSize: 8)),
                  pw.Text(
                    'واصل: ${_n(before)} | باقٍ: ${_n(remaining)} | إجمالي: ${_n(total)} ${AppStrings.currencyEGP}',
                    style: pw.TextStyle(font: fontRegular, fontSize: 8),
                  ),
                ],
              ),
            );
          }),
        ],
        if (outgoings.isNotEmpty) ...[
          pw.SizedBox(height: 6),
          pw.Text('الخوارج:', style: pw.TextStyle(font: fontBold, fontSize: 9, color: PdfColors.grey800)),
          pw.SizedBox(height: 2),
          ...outgoings.map((o) {
            final title = o['title'] ?? '-';
            final amount = ((o['amount'] as num?)?.toDouble() ?? 0.0).truncateToDouble();
            final notes = o['notes'] as String? ?? '';
            return pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 1),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('• ${_fx(title)}${notes.isNotEmpty ? ' - ${_fx(notes)}' : ''}', style: pw.TextStyle(font: fontRegular, fontSize: 8)),
                  pw.Text('${_n(amount)} ${AppStrings.currencyEGP}', style: pw.TextStyle(font: fontRegular, fontSize: 8)),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  static pw.Widget _buildTransactionPdfDetails(
    Map<dynamic, dynamic>? snap,
    ActivityRecordEntity record,
    pw.Font fontRegular,
    pw.Font fontBold,
  ) {
    final traderName = snap?['traderName'] as String? ?? '-';
    final vehicleNumber = snap?['vehicleNumber'] as String? ?? '';
    final totalAmount = ((snap?['totalAmount'] as num?)?.toDouble() ?? record.financialImpact).truncateToDouble();
    final receivedAmount = ((snap?['receivedAmount'] as num?)?.toDouble() ?? 0.0).truncateToDouble();
    final remainingAmount = ((snap?['remainingAmount'] as num?)?.toDouble() ?? (totalAmount - receivedAmount)).truncateToDouble();
    final cashAmount = ((snap?['cashAmount'] as num?)?.toDouble() ?? receivedAmount).truncateToDouble();
    final walletAmount = ((snap?['walletAmount'] as num?)?.toDouble() ?? 0.0).truncateToDouble();
    final instapayAmount = ((snap?['instapayAmount'] as num?)?.toDouble() ?? 0.0).truncateToDouble();

    final netWeight = (snap?['netWeight'] as num?)?.toDouble() ?? 0.0;
    final pricePerKg = (snap?['pricePerKg'] as num?)?.toDouble() ?? 0.0;

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'التاجر: ${_fx(traderName)}${vehicleNumber.isNotEmpty ? ' - $vehicleNumber' : ''}',
              style: pw.TextStyle(font: fontBold, fontSize: 9),
            ),
            pw.Text(
              'الوزن: ${_weightFmt.format(netWeight)} كجم | السعر: ${pricePerKg.toStringAsFixed(2)} ${AppStrings.currencyEGP}',
              style: pw.TextStyle(font: fontRegular, fontSize: 8, color: PdfColors.grey700),
            ),
          ],
        ),
        pw.SizedBox(height: 4),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'المبلغ: ${_n(totalAmount)} ${AppStrings.currencyEGP}',
              style: pw.TextStyle(font: fontBold, fontSize: 9, color: PdfColors.blue900),
            ),
            pw.Text(
              'الواصل: ${_n(receivedAmount)} ${AppStrings.currencyEGP}',
              style: pw.TextStyle(font: fontBold, fontSize: 9, color: PdfColors.green900),
            ),
            pw.Text(
              'المتبقي: ${_n(remainingAmount)} ${AppStrings.currencyEGP}',
              style: pw.TextStyle(
                font: fontBold,
                fontSize: 9,
                color: remainingAmount > 0 ? PdfColors.red900 : PdfColors.grey700,
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 3),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          decoration: pw.BoxDecoration(
            color: PdfColors.grey100,
            borderRadius: pw.BorderRadius.circular(3),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('تفاصيل الواصل:', style: pw.TextStyle(font: fontRegular, fontSize: 8, color: PdfColors.grey700)),
              pw.Text('نقدي: ${_n(cashAmount)}', style: pw.TextStyle(font: fontRegular, fontSize: 8)),
              pw.Text('محفظة: ${_n(walletAmount)}', style: pw.TextStyle(font: fontRegular, fontSize: 8)),
              pw.Text('إنستا باي: ${_n(instapayAmount)}', style: pw.TextStyle(font: fontRegular, fontSize: 8)),
            ],
          ),
        ),
      ],
    );
  }
}
