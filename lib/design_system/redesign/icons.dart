import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

enum SiniearRedesignIcon {
  person('person', 32, 32),
  arrow('arrow', 24, 24),
  home('nav_home', 24, 24),
  people('nav_people', 24, 24),
  cards('nav_cards', 24, 24),
  profile('nav_profile', 24, 24),
  clubBadge('club_badge', 56, 56),
  favoriteOn('favorite_on', 24, 24),
  favoriteOff('favorite_off', 24, 24),
  radioOn('radio_on', 24, 24),
  radioOff('radio_off', 24, 24),
  repliesDown('replies_down', 24, 24),
  repliesUp('replies_up', 24, 24),
  commentMenu('comment_menu', 24, 24),
  connection('connection', 48, 112),
  scanGuide('scan_guide', 288, 288),
  savedCheck('saved_check', 64, 64),
  titleSilver('title_tier_silver', 12, 12),
  titleGold('title_tier_gold', 12, 12),
  titleDiamond('title_tier_diamond', 12, 12);

  const SiniearRedesignIcon(this.asset, this.width, this.height);
  final String asset;
  final double width;
  final double height;
}

/// Uses the exported Figma asset at its original geometry.
class SiniearRedesignSvg extends StatelessWidget {
  const SiniearRedesignSvg(this.icon, {super.key, this.color});
  final SiniearRedesignIcon icon;
  final Color? color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/icons/redesign/${icon.asset}.svg',
    width: icon.width,
    height: icon.height,
    colorFilter: color == null
        ? null
        : ColorFilter.mode(color!, BlendMode.srcIn),
    excludeFromSemantics: true,
  );
}
