import '../constants/app_strings.dart';
import 'formatters.dart';

/// Form validation helpers for input fields.
abstract class AppValidators {
  /// Validate required non-empty string
  static String? validateRequired(String? value) {
    if (value == null || value.trim().isEmpty) {
      return AppStrings.requiredField;
    }
    return null;
  }

  /// Validate positive number
  static String? validateNumber(String? value) {
    final requiredError = validateRequired(value);
    if (requiredError != null) return requiredError;

    final normalized = AppFormatters.normalizeNumberString(value!);
    final parsed = double.tryParse(normalized);
    if (parsed == null || parsed < 0) {
      return AppStrings.invalidNumber;
    }
    return null;
  }

  /// Validate positive integer. A decimal such as 1.5 is rejected, because a
  /// count can only be a whole number.
  static String? validateInteger(String? value) {
    final requiredError = validateRequired(value);
    if (requiredError != null) return requiredError;

    final normalized = AppFormatters.normalizeNumberString(value!);
    final parsed = double.tryParse(normalized);
    if (parsed == null || parsed < 0 || parsed != parsed.truncateToDouble()) {
      return AppStrings.invalidNumber;
    }
    return null;
  }
}
