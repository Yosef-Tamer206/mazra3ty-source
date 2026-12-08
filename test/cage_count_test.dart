import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mazra3ty/core/utils/input_formatters.dart';

void main() {
  const formatter = DigitsOnlyFormatter();

  TextEditingValue edit(String oldText, String newText) {
    return formatter.formatEditUpdate(
      TextEditingValue(text: oldText),
      TextEditingValue(text: newText),
    );
  }

  test('a decimal cage count is rejected', () {
    expect(edit('1', '1.').text, '1');
    expect(edit('1.', '1.5').text, '1.');
    expect(edit('15', '15,5').text, '15');
  });

  test('whole numbers are accepted, including Arabic digits', () {
    expect(edit('', '12').text, '12');
    expect(edit('', '١٢٣').text, '١٢٣');
    expect(edit('12', '123').text, '123');
  });

  test('clearing the field is allowed', () {
    expect(edit('12', '').text, '');
  });
}
