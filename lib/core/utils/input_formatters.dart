import 'package:flutter/services.dart';

/// Accepts whole numbers only.
///
/// Arabic-Indic (٠-٩) and Persian (۰-۹) digits are allowed because the app
/// reads them everywhere, but a decimal separator, a minus sign or a space is
/// dropped, so a count field can never hold something like "1.5".
class DigitsOnlyFormatter extends TextInputFormatter {
  const DigitsOnlyFormatter();

  static final RegExp _digits = RegExp(r'^[0-9\u0660-\u0669\u06F0-\u06F9]*$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return _digits.hasMatch(newValue.text) ? newValue : oldValue;
  }
}
