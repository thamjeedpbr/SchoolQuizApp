import 'package:flutter/services.dart';

/// Keeps a field to English: every character outside plain ASCII is dropped,
/// so Malayalam cannot be typed or pasted in. With [capitals], small letters
/// become capitals as they are typed. Used by the sign-up form.
class EnglishFormatter extends TextInputFormatter {
  const EnglishFormatter({this.capitals = false});
  final bool capitals;

  static final _other = RegExp(r'[^\x20-\x7E]');

  String _clean(String s) {
    final ascii = s.replaceAll(_other, '');
    return capitals ? ascii.toUpperCase() : ascii;
  }

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = _clean(newValue.text);
    if (text == newValue.text) return newValue;

    // The cursor stays where it was, less anything dropped before it.
    int at(int offset) => offset < 0 ? offset : _clean(newValue.text.substring(0, offset)).length;

    return TextEditingValue(
      text: text,
      selection: newValue.selection.copyWith(
        baseOffset: at(newValue.selection.baseOffset),
        extentOffset: at(newValue.selection.extentOffset),
      ),
      // Same length means only the case changed, so the keyboard's word in
      // progress still lines up. Otherwise it no longer does.
      composing: text.length == newValue.text.length ? newValue.composing : TextRange.empty,
    );
  }
}
