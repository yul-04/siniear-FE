import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../tokens.dart';

class SiniearPageHeader extends StatelessWidget {
  const SiniearPageHeader({
    super.key,
    required this.contextLabel,
    required this.title,
    required this.onSettings,
    this.contextWidget,
    this.titleAction,
    this.formTypography = false,
    this.settingsTop = -8,
  });

  final String contextLabel;
  final String title;
  final VoidCallback onSettings;
  final Widget? contextWidget;
  final Widget? titleAction;
  final bool formTypography;
  final double settingsTop;
  TextStyle get _titleStyle =>
      formTypography ? SiniearTypography.formTitle : SiniearTypography.title;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 56),
            child:
                contextWidget ??
                Text(
                  contextLabel,
                  style: formTypography
                      ? SiniearTypography.formRegular
                      : SiniearTypography.regular,
                ),
          ),
          const SizedBox(height: 8),
          if (titleAction == null)
            Text(title, style: _titleStyle)
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: Text(title, style: _titleStyle)),
                const SizedBox(width: 16),
                titleAction!,
              ],
            ),
        ],
      ),
      Positioned(
        right: 0,
        top: settingsTop,
        child: IconButton(
          tooltip: '설정',
          onPressed: onSettings,
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          padding: const EdgeInsets.all(12),
          style: IconButton.styleFrom(
            shape: const RoundedRectangleBorder(
              borderRadius: SiniearRadii.field,
            ),
          ),
          icon: SvgPicture.asset(
            'assets/icons/settings.svg',
            width: 24,
            height: 24,
            excludeFromSemantics: true,
          ),
        ),
      ),
    ],
  );
}
