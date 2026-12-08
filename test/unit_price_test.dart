import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:mazra3ty/core/utils/formatters.dart';

void main() {
  final unitFmt = NumberFormat('#,##0.##', 'ar');
  final wholeFmt = NumberFormat('#,##0', 'ar');

  group('price per kg keeps its fraction', () {
    test('a fractional price keeps its decimals', () {
      expect(AppFormatters.formatUnitPrice(12.75), '${unitFmt.format(12.75)} ج.م');
      expect(AppFormatters.formatUnitPrice(12.75), contains(RegExp('[.,٫]')));
    });

    test('a whole price shows no trailing zeros', () {
      expect(AppFormatters.formatUnitPrice(12), '${wholeFmt.format(12)} ج.م');
    });

    test('money totals are still shown in whole pounds', () {
      expect(AppFormatters.formatCurrency(12.75), '${wholeFmt.format(12)} ج.م');
    });
  });
}
