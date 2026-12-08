abstract class ArabicMoneyFormatter {
  static const List<String> _ones = [
    '',
    'واحد',
    'اثنان',
    'ثلاثة',
    'أربعة',
    'خمسة',
    'ستة',
    'سبعة',
    'ثمانية',
    'تسعة',
    'عشرة',
    'أحد عشر',
    'إثنا عشر',
    'ثلاثة عشر',
    'أربعة عشر',
    'خمسة عشر',
    'ستة عشر',
    'سبعة عشر',
    'ثمانية عشر',
    'تسعة عشر',
  ];

  static const List<String> _tens = [
    '',
    'عشرة',
    'عشرون',
    'ثلاثون',
    'أربعون',
    'خمسون',
    'ستون',
    'سبعون',
    'ثمانون',
    'تسعون',
  ];

  static const List<String> _hundreds = [
    '',
    'مائة',
    'مائتان',
    'ثلاثمائة',
    'أربعمائة',
    'خمسمائة',
    'ستمائة',
    'سبعمائة',
    'ثمانمائة',
    'تسعمائة',
  ];

  static String toArabicWords(double amount) {
    if (amount.isNaN || amount.isInfinite) return '';

    final integerPart = amount.truncate().abs();

    if (integerPart == 0) {
      return 'صفر جنيه';
    }

    final StringBuffer result = StringBuffer();
    result.write(_convertGroup(integerPart));
    result.write(' ');
    result.write(_getPoundUnit(integerPart));

    return result.toString().trim();
  }

  static String _convertGroup(int number) {
    if (number == 0) return '';

    if (number < 20) {
      return _ones[number];
    }

    if (number < 100) {
      final ones = number % 10;
      final tens = number ~/ 10;
      if (ones == 0) {
        return _tens[tens];
      }
      return '${_ones[ones]} و${_tens[tens]}';
    }

    if (number < 1000) {
      final hundreds = number ~/ 100;
      final remainder = number % 100;
      if (remainder == 0) {
        return _hundreds[hundreds];
      }
      return '${_hundreds[hundreds]} و${_convertGroup(remainder)}';
    }

    if (number < 1000000) {
      final thousands = number ~/ 1000;
      final remainder = number % 1000;
      final thousandsText = _getThousandsText(thousands);
      if (remainder == 0) {
        return thousandsText;
      }
      return '$thousandsText و${_convertGroup(remainder)}';
    }

    if (number < 1000000000) {
      final millions = number ~/ 1000000;
      final remainder = number % 1000000;
      final millionsText = _getMillionsText(millions);
      if (remainder == 0) {
        return millionsText;
      }
      return '$millionsText و${_convertGroup(remainder)}';
    }

    return number.toString();
  }

  static String _getThousandsText(int thousands) {
    if (thousands == 1) return 'ألف';
    if (thousands == 2) return 'ألفان';
    if (thousands >= 3 && thousands <= 10) return '${_ones[thousands]} آلاف';
    return '${_convertGroup(thousands)} ألف';
  }

  static String _getMillionsText(int millions) {
    if (millions == 1) return 'مليون';
    if (millions == 2) return 'مليونان';
    if (millions >= 3 && millions <= 10) return '${_ones[millions]} ملايين';
    return '${_convertGroup(millions)} مليون';
  }

  static String _getPoundUnit(int amount) {
    if (amount == 1) return 'جنيه';
    if (amount == 2) return 'جنيهان';
    if (amount >= 3 && amount <= 10) return 'جنيهات';
    return 'جنيه';
  }
}

