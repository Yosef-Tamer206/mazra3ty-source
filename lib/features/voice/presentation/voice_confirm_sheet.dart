import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme_extension.dart';
import '../domain/voice_intent.dart';

/// Shows exactly what was understood, before anything is written.
///
/// Money and weight never reach the database from here: confirming opens the
/// app's own form, prefilled, so the normal validation runs too.
class VoiceConfirmSheet extends StatelessWidget {
  final VoiceIntent intent;

  const VoiceConfirmSheet({super.key, required this.intent});

  static Future<bool?> show(BuildContext context, VoiceIntent intent) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => VoiceConfirmSheet(intent: intent),
    );
  }

  static final NumberFormat _money = NumberFormat('#,##0.##', 'en');

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final rows = _rows(context);

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: c.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'فهمت كده',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => Navigator.pop(context, false),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: c.scaffoldBackground,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.close_rounded, size: 16, color: c.textSecondary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: c.scaffoldBackground,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.mic_rounded, size: 15, color: c.textMuted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '«${intent.rawText}»',
                      style: TextStyle(fontSize: 12.5, color: c.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: c.border),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < rows.length; i++)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        border: i == rows.length - 1
                            ? null
                            : Border(bottom: BorderSide(color: c.divider)),
                      ),
                      child: Row(
                        children: [
                          Text(
                            rows[i].key,
                            style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                          ),
                          const Spacer(),
                          Flexible(
                            child: Text(
                              rows[i].value,
                              textAlign: TextAlign.left,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: c.primary,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  'تأكيد',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: c.border, width: 1.5),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(
                      'تعديل الأرقام',
                      style: TextStyle(fontSize: 13, color: c.textPrimary),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text('ألغي', style: TextStyle(fontSize: 13, color: c.textSecondary)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'مش هيتحفظ حاجة غير لما تدوس تأكيد',
              style: TextStyle(fontSize: 10.5, color: c.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  List<_Row> _rows(BuildContext context) {
    final date = intent.date ?? DateTime.now();
    final dateText = _dateText(date);
    final trader = intent.traderName;
    final number = intent.traderNumber;
    final traderText = trader == null
        ? '—'
        : (number == null || number == 0 ? trader : '$trader · تاجر رقم $number');

    switch (intent.type) {
      case VoiceIntentType.addWeight:
        return [
          _Row('العملية', 'إضافة وزن'),
          if (trader != null) _Row('التاجر', traderText),
          _Row('الوزن', '${_money.format(intent.weightKg ?? 0)} كجم'),
          _Row('التاريخ', dateText),
          if (intent.remainingBefore != null)
            _Row('هيضاف على',
                'حساب $trader · الباقي عليه ${_money.format(intent.remainingBefore!)} ج.م'),
        ];
      case VoiceIntentType.addCollection:
        return [
          _Row('العملية', 'إضافة تحصيل'),
          _Row('التاجر', traderText),
          _Row('المبلغ', '${_money.format(intent.amount ?? 0)} ج.م'),
          _Row('التاريخ', dateText),
          if (intent.remainingBefore != null)
            _Row('هيتخصم من',
                'حساب $trader · الباقي عليه ${_money.format(intent.remainingBefore!)} ج.م'),
        ];
      case VoiceIntentType.addTrader:
        return [
          _Row('العملية', 'إضافة تاجر'),
          _Row('الاسم', intent.traderName ?? '—'),
          if (intent.vehicleNumber != null)
            _Row('رقم العربية', intent.vehicleNumber!),
        ];
      case VoiceIntentType.setRow:
        return [
          _Row('العملية', 'إدخال في صف الحساب'),
          if (trader != null) _Row('التاجر', traderText),
          if (intent.weightKg != null)
            _Row('الوزن', '${_money.format(intent.weightKg!)} كجم'),
          if (intent.cageCount != null)
            _Row('عدد الأقفاص', _money.format(intent.cageCount!)),
        ];
      case VoiceIntentType.addOutgoing:
        return [
          _Row('العملية', 'إضافة خارج'),
          _Row('المبلغ', '${_money.format(intent.amount ?? 0)} ج.م'),
          if (intent.note != null) _Row('البيان', intent.note!),
          _Row('التاريخ', dateText),
        ];
      default:
        return [_Row('العملية', '—')];
    }
  }
}

class _Row {
  final String key;
  final String value;
  const _Row(this.key, this.value);
}

// Written out by hand on purpose: DateFormat with the 'ar' locale needs the
// locale data initialised, and this must never throw inside a sheet.
const List<String> _weekdays = [
  'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد',
];
const List<String> _months = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

String _dateText(DateTime date) {
  final today = DateTime.now();
  final isToday = date.year == today.year && date.month == today.month && date.day == today.day;
  final label = isToday ? 'النهاردة' : 'يوم';
  return '$label، ${_weekdays[date.weekday - 1]} ${date.day} ${_months[date.month - 1]}';
}
