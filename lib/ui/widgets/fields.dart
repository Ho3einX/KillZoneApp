import 'package:flutter/services.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/persian.dart';
import '../theme.dart';

class KzTextField extends StatelessWidget {
  const KzTextField({
    super.key,
    required this.controller,
    this.focusNode,
    this.label,
    this.hint,
    this.errorText,
    this.description,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.onChanged,
    this.inputFormatters,
    this.maxLength,
    this.minLines,
    this.maxLines = 1,
    this.enabled = true,
    this.autofocus = false,
    this.ltr = false,
    this.textAlign,
    this.autofillHints,
    this.prefix,
    this.suffix,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String? label;
  final String? hint;
  final String? errorText;
  final String? description;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;
  final int? minLines;
  final int? maxLines;
  final bool enabled;
  final bool autofocus;
  final bool ltr;
  final TextAlign? textAlign;
  final Iterable<String>? autofillHints;
  final Widget? prefix;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    return FTextField(
      control: FTextFieldControl.managed(
        controller: controller,
        onChange: onChanged == null ? null : (value) => onChanged!(value.text),
      ),
      size: FTextFieldSizeVariant.lg,
      focusNode: focusNode,
      label: label == null ? null : Text(label!, style: KzText.label),
      hint: hint,
      description: description == null ? null : Text(description!, style: KzText.caption),
      error: errorText == null ? null : Text(errorText!, style: KzText.small.copyWith(color: KzColors.redLight)),
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onSubmit: onSubmitted,
      inputFormatters: inputFormatters,
      maxLength: maxLength,
      minLines: minLines,
      maxLines: maxLines,
      enabled: enabled,
      autofocus: autofocus,
      autocorrect: false,
      enableSuggestions: !ltr,
      textDirection: ltr ? TextDirection.ltr : null,
      textAlign: textAlign ?? TextAlign.start,
      autofillHints: autofillHints,
      prefixBuilder: prefix == null ? null : (context, style, variants) => prefix!,
      suffixBuilder: suffix == null ? null : (context, style, variants) => suffix!,
      clearable: (_) => false,
    );
  }
}

class PersianDigitsFormatter extends TextInputFormatter {
  const PersianDigitsFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final latin = Fa.latinDigits(newValue.text);
    if (latin == newValue.text) return newValue;
    return newValue.copyWith(text: latin);
  }
}

class DigitsOnlyFormatter extends TextInputFormatter {
  const DigitsOnlyFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = Fa.latinDigits(newValue.text).replaceAll(RegExp(r'[^0-9]'), '');
    if (digits == newValue.text) return newValue;
    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
    );
  }
}

class ThousandsFormatter extends TextInputFormatter {
  const ThousandsFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = Fa.latinDigits(newValue.text).replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final trimmed = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    final buffer = StringBuffer();
    for (var i = 0; i < trimmed.length; i++) {
      if (i > 0 && (trimmed.length - i) % 3 == 0) buffer.write(',');
      buffer.write(trimmed[i]);
    }
    final text = buffer.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  static int? parse(String text) => int.tryParse(Fa.latinDigits(text).replaceAll(RegExp(r'[^0-9]'), ''));

  static String format(int value) => const ThousandsFormatter()
      .formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: value.toString()))
      .text;
}

class CardNumberFormatter extends TextInputFormatter {
  const CardNumberFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = Fa.latinDigits(newValue.text).replaceAll(RegExp(r'[^0-9]'), '');
    final capped = digits.length > 16 ? digits.substring(0, 16) : digits;
    final buffer = StringBuffer();
    for (var i = 0; i < capped.length; i++) {
      if (i > 0 && i % 4 == 0) buffer.write(' ');
      buffer.write(capped[i]);
    }
    final text = buffer.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
