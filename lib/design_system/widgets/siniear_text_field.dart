import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens.dart';

class SiniearTextField extends StatelessWidget {
  const SiniearTextField({
    super.key,
    required this.label,
    this.hintText,
    this.hintStyle,
    this.controller,
    this.focusNode,
    this.validator,
    this.onChanged,
    this.onFieldSubmitted,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.autofillHints,
    this.obscureText = false,
    this.enabled = true,
    this.readOnly = false,
    this.multiline = false,
    this.maxLength,
    this.helperText,
    this.errorText,
    this.counterText,
    this.multilineMinLines = 4,
    this.multilineMinHeight = 120,
    this.contentPadding,
  }) : assert(!multiline || !obscureText);

  final String label;
  final String? hintText;
  final TextStyle? hintStyle;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final bool obscureText;
  final bool enabled;
  final bool readOnly;
  final bool multiline;
  final int? maxLength;
  final String? helperText;
  final String? errorText;
  final String? counterText;
  final int multilineMinLines;
  final double multilineMinHeight;
  final EdgeInsetsGeometry? contentPadding;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: SiniearTypography.formRegular),
      const SizedBox(height: SiniearSpacing.small),
      Semantics(
        label: label,
        child: TextFormField(
          controller: controller,
          focusNode: focusNode,
          style: SiniearTypography.formRegular,
          enabled: enabled,
          readOnly: readOnly,
          obscureText: obscureText,
          minLines: multiline ? multilineMinLines : null,
          maxLines: multiline ? null : 1,
          maxLength: maxLength,
          keyboardType:
              keyboardType ??
              (multiline ? TextInputType.multiline : TextInputType.text),
          textInputAction: textInputAction,
          inputFormatters: inputFormatters,
          autofillHints: autofillHints,
          validator: validator,
          onChanged: onChanged,
          onFieldSubmitted: onFieldSubmitted,
          textAlignVertical: TextAlignVertical.top,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: hintStyle,
            helperText: helperText,
            errorText: errorText,
            counterText: counterText,
            constraints: BoxConstraints(
              minHeight: multiline ? multilineMinHeight : 56,
            ),
            contentPadding:
                contentPadding ??
                EdgeInsets.fromLTRB(16, 15, 16, multiline ? 7 : 15),
          ),
        ),
      ),
    ],
  );
}
