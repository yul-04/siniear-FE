import 'package:flutter/material.dart';
import '../../design_system/design_system.dart';

class CallPageHeader extends StatelessWidget {
  const CallPageHeader({
    super.key,
    required this.backLabel,
    required this.title,
    required this.onBack,
  });
  final String backLabel;
  final String title;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextButton.icon(
        onPressed: onBack,
        icon: const Icon(Icons.chevron_left, size: 12),
        label: Text(backLabel),
        style: TextButton.styleFrom(
          foregroundColor: SiniearColors.text,
          textStyle: SiniearTypography.formRegular,
          padding: EdgeInsets.zero,
          minimumSize: const Size(0, 24),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
      const SizedBox(height: 8),
      Text(title, style: SiniearTypography.formTitle),
    ],
  );
}

class CallPageFooter extends StatelessWidget {
  const CallPageFooter({
    super.key,
    required this.label,
    required this.onPressed,
    this.secondary = false,
    this.loading = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool secondary;
  final bool loading;
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: SiniearButton(
            label: label,
            onPressed: onPressed,
            formTypography: true,
            isLoading: loading,
            variant: secondary
                ? SiniearButtonVariant.secondary
                : SiniearButtonVariant.primary,
          ),
        ),
      ),
    ),
  );
}
