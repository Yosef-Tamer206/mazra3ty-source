import 'package:intl/intl.dart';

import '../constants/app_constants.dart';

class TransactionBalanceStatus {
  final double normTotal;
  final double normReceived;
  final double remainingAmount;
  final bool isDueToTrader;
  final bool isSettled;

  const TransactionBalanceStatus({
    required this.normTotal,
    required this.normReceived,
    required this.remainingAmount,
    required this.isDueToTrader,
    required this.isSettled,
  });
}

abstract class AppFormatters {
  static final NumberFormat _integerFormat = NumberFormat(
    '#,##0',
    AppConstants.defaultLocale,
  );

  static final NumberFormat _decimalFormat = NumberFormat(
    '#,##0.######',
    AppConstants.defaultLocale,
  );

  static final NumberFormat _unitPriceFormat = NumberFormat(
    '#,##0.##',
    AppConstants.defaultLocale,
  );

  static double truncateToWholePounds(double amount) {
    if (amount.isNaN || amount.isInfinite) return 0.0;
    return amount.truncateToDouble();
  }

  static TransactionBalanceStatus calculateBalanceStatus(
    double totalAmount,
    double receivedAmount,
  ) {
    final normTotal = truncateToWholePounds(totalAmount);
    final normReceived = truncateToWholePounds(receivedAmount);

    if (normReceived == normTotal) {
      return TransactionBalanceStatus(
        normTotal: normTotal,
        normReceived: normReceived,
        remainingAmount: 0.0,
        isDueToTrader: false,
        isSettled: true,
      );
    } else if (normReceived > normTotal) {
      return TransactionBalanceStatus(
        normTotal: normTotal,
        normReceived: normReceived,
        remainingAmount: normReceived - normTotal,
        isDueToTrader: true,
        isSettled: false,
      );
    } else {
      return TransactionBalanceStatus(
        normTotal: normTotal,
        normReceived: normReceived,
        remainingAmount: normTotal - normReceived,
        isDueToTrader: false,
        isSettled: false,
      );
    }
  }

  static String formatCurrency(double amount) {
    final wholeAmount = truncateToWholePounds(amount).toInt();
    final formatted = _integerFormat.format(wholeAmount);
    const symbol = AppConstants.defaultCurrency;
    // Non-breaking space keeps the amount and the currency symbol on one
    // line, so "ج.م" never wraps away from the number.
    return symbol.isEmpty ? formatted : '$formatted\u00A0$symbol';
  }

  /// Price per unit (for example the price of a kilo) is allowed to be a
  /// fraction, so it keeps up to two decimals instead of the whole-pound
  /// money format used for totals.
  static String formatUnitPrice(double price) {
    if (price.isNaN || price.isInfinite) return '0';
    final formatted = _unitPriceFormat.format(price);
    const symbol = AppConstants.defaultCurrency;
    // Non-breaking space keeps the amount and the currency symbol on one
    // line, so "ج.م" never wraps away from the number.
    return symbol.isEmpty ? formatted : '$formatted\u00A0$symbol';
  }

  static String formatNumber(num value) {
    if (value.isNaN || value.isInfinite) return '0';
    final doubleVal = value.toDouble();
    if (doubleVal == doubleVal.truncateToDouble()) {
      return _integerFormat.format(doubleVal.truncate());
    }
    return _decimalFormat.format(doubleVal);
  }

  static String formatWeight(double weight) {
    if (weight.isNaN || weight.isInfinite) return '0 كجم';
    if (weight == weight.truncateToDouble()) {
      return '${_integerFormat.format(weight.truncate())} كجم';
    }
    return '${_decimalFormat.format(weight)} كجم';
  }

  static String normalizeNumberString(String value) {
    var clean = value.trim();
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    const persianDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    for (int i = 0; i < 10; i++) {
      clean = clean.replaceAll(arabicDigits[i], '$i');
      clean = clean.replaceAll(persianDigits[i], '$i');
    }
    clean = clean.replaceAll('٫', '.').replaceAll(',', '.');
    return clean;
  }

  static double parseDouble(String value, {double defaultValue = 0.0}) {
    final cleanValue = normalizeNumberString(value);
    final parsed = double.tryParse(cleanValue);
    return parsed ?? defaultValue;
  }

  static int parseInt(String value, {int defaultValue = 0}) {
    final cleanValue = normalizeNumberString(value);
    final parsedDouble = double.tryParse(cleanValue);
    if (parsedDouble != null) return parsedDouble.truncate();
    return int.tryParse(cleanValue) ?? defaultValue;
  }
}
