import 'package:flutter/material.dart';

import '../tokens.dart';

/// 신이어/MeetingCard (Figma 3:39).
class SiniearMeetingCard extends StatelessWidget {
  const SiniearMeetingCard({
    super.key,
    required this.category,
    required this.title,
    required this.when,
    required this.where,
    required this.onTap,
  }) : formTypography = false,
       minHeight = 176;

  /// 신이어/ClubMeetingCard (Figma 62:352).
  const SiniearMeetingCard.club({
    super.key,
    required this.category,
    required this.title,
    required this.when,
    required this.where,
    required this.onTap,
  }) : formTypography = true,
       minHeight = 168;

  final bool formTypography;
  final double minHeight;

  final String category;
  final String title;
  final String when;
  final String where;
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
        constraints: BoxConstraints(minHeight: minHeight),
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                category,
                style: formTypography
                    ? SiniearTypography.formRegular
                    : SiniearTypography.regular,
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: formTypography
                    ? SiniearTypography.formMedium
                    : SiniearTypography.medium,
              ),
              const SizedBox(height: 8),
              Text(
                when,
                style: formTypography
                    ? SiniearTypography.formRegular
                    : SiniearTypography.regular,
              ),
              const SizedBox(height: 8),
              Text(
                where,
                style: formTypography
                    ? SiniearTypography.formRegular
                    : SiniearTypography.regular,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
