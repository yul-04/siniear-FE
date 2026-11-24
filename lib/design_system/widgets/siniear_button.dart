import 'package:flutter/material.dart';

import '../tokens.dart';

enum SiniearButtonVariant { primary, secondary }

class SiniearButton extends StatelessWidget {
  const SiniearButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = SiniearButtonVariant.primary,
    this.isLoading = false,
    this.formTypography = false,
    this.borderRadius,
  });

  final String label;
  final VoidCallback? onPressed;
  final SiniearButtonVariant variant;
  final bool isLoading;
  final bool formTypography;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final child = isLoading
        ? Semantics(
            label: '$label 처리 중',
            liveRegion: true,
            child: const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        : Text(label, textAlign: TextAlign.center);
    final style = ButtonStyle(
      textStyle: formTypography
          ? const WidgetStatePropertyAll(SiniearTypography.formMedium)
          : null,
      shape: borderRadius == null
          ? null
          : WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: borderRadius!),
            ),
    );
    return SizedBox(
      width: double.infinity,
      child: switch (variant) {
        SiniearButtonVariant.primary => FilledButton(
          onPressed: isLoading ? null : onPressed,
          style: style,
          child: child,
        ),
        SiniearButtonVariant.secondary => OutlinedButton(
          onPressed: isLoading ? null : onPressed,
          style: style,
          child: child,
        ),
      },
    );
  }
}
