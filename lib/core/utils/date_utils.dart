import 'package:intl/intl.dart';

import '../constants/app_constants.dart';

/// Date formatting and parsing helpers for Arabic locale.
abstract class AppDateUtils {
  static final DateFormat _shortDateFormat = DateFormat(
    'yyyy/MM/dd',
    AppConstants.defaultLocale,
  );

  static final DateFormat _longDateFormat = DateFormat(
    'EEEE, d MMMM yyyy',
    AppConstants.defaultLocale,
  );

  static final DateFormat _dateTimeFormat = DateFormat(
    'yyyy/MM/dd hh:mm a',
    AppConstants.defaultLocale,
  );

  static String formatDate(DateTime date) {
    return _shortDateFormat.format(date);
  }

  static String formatDateLong(DateTime date) {
    return _longDateFormat.format(date);
  }

  static String formatDateTime(DateTime date) {
    return _dateTimeFormat.format(date);
  }

  /// Return start of day (00:00:00)
  static DateTime startOfDay(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  /// Return end of day (23:59:59)
  static DateTime endOfDay(DateTime date) {
    return DateTime(date.year, date.month, date.day, 23, 59, 59);
  }
}
