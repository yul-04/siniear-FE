import 'package:flutter/material.dart';
import '../tokens.dart';

/// Figma 신이어/CallHistoryCard (71:537).
class SiniearCallHistoryCard extends StatelessWidget {
  const SiniearCallHistoryCard({
    super.key,
    required this.date,
    required this.state,
    required this.summary,
    required this.onTap,
    this.hasSummary = false,
  });
  final String date;
  final String state;
  final String summary;
  final bool hasSummary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: SiniearColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: SiniearRadii.control,
      side: BorderSide(color: SiniearColors.border),
    ),
    child: InkWell(
      borderRadius: SiniearRadii.control,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 120),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(17, 17, 17, 15),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(date, style: SiniearTypography.formRegular),
              const SizedBox(height: 8),
              Text(state, style: SiniearTypography.formRegular),
              const SizedBox(height: 8),
              Row(
                children: [
                  Flexible(
                    child: Text(summary, style: SiniearTypography.formRegular),
                  ),
                  if (hasSummary) ...[
                    const SizedBox(width: 8),
                    const Icon(Icons.chevron_right, size: 12),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
