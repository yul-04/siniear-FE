import 'package:flutter/material.dart';
import '../design_system.dart';
import 'icons.dart';

/// The title, grade marker and grade label shared by cards and title controls.
class SiniearActivityTitle extends StatelessWidget {
  const SiniearActivityTitle({
    super.key,
    required this.title,
    this.tier,
    this.style,
    this.gradeStyle,
    this.center = false,
    this.maxLines,
  });
  final String title;
  final String? tier;
  final TextStyle? style, gradeStyle;
  final bool center;
  final int? maxLines;
  @override
  Widget build(BuildContext context) {
    final grade = switch (tier) {
      'silver' => (SiniearRedesignIcon.titleSilver, '실버'),
      'gold' => (SiniearRedesignIcon.titleGold, '골드'),
      'diamond' => (SiniearRedesignIcon.titleDiamond, '다이아'),
      _ => null,
    };
    final textStyle = style ?? SiniearTypography.formRegular;
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: center
          ? MainAxisAlignment.center
          : MainAxisAlignment.start,
      children: [
        Flexible(
          child: Text(
            title,
            style: textStyle,
            textAlign: center ? TextAlign.center : TextAlign.start,
            maxLines: maxLines,
            overflow: maxLines == null ? null : TextOverflow.ellipsis,
          ),
        ),
        if (grade != null) ...[
          const SizedBox(width: 8),
          SiniearRedesignSvg(grade.$1),
          const SizedBox(width: 8),
          Text(
            grade.$2,
            style:
                gradeStyle ??
                textStyle.copyWith(color: SiniearColors.navInactive),
          ),
        ],
      ],
    );
  }
}
