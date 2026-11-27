import 'package:flutter/material.dart';

import '../tokens.dart';

/// Figma selection chips, also used with form typography for meeting tabs.
class SiniearChoiceButton extends StatelessWidget {
  const SiniearChoiceButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
    this.formTypography = false,
    this.textStyle,
    this.minWidth = 80,
    this.borderRadius = SiniearRadii.control,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;
  final bool formTypography;
  final TextStyle? textStyle;
  final double minWidth;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: selected
            ? SiniearColors.tint
            : SiniearColors.background,
        foregroundColor: SiniearColors.text,
        side: BorderSide(
          color: selected ? SiniearColors.primary : SiniearColors.border,
        ),
        textStyle:
            textStyle ??
            (formTypography
                ? SiniearTypography.formMedium
                : SiniearTypography.medium),
        minimumSize: Size(minWidth, 56),
        padding: const EdgeInsets.all(8),
        shape: RoundedRectangleBorder(borderRadius: borderRadius),
      ),
      child: Text(label, textAlign: TextAlign.center),
    ),
  );
}
