import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../tokens.dart';

enum SiniearDestination {
  home('홈', 'home'),
  explore('모임 탐색', 'search'),
  meetings('내 모임', 'calendar'),
  calls('안부전화', 'phone');

  const SiniearDestination(this.label, this.asset);
  final String label;
  final String asset;
}

class SiniearBottomNavigation extends StatelessWidget {
  const SiniearBottomNavigation({
    super.key,
    required this.selectedDestination,
    required this.onDestinationSelected,
  });

  final SiniearDestination selectedDestination;
  final ValueChanged<SiniearDestination> onDestinationSelected;

  @override
  Widget build(BuildContext context) => Material(
    color: SiniearColors.background,
    borderRadius: SiniearRadii.control,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(SiniearSpacing.small),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final destination in SiniearDestination.values)
              Expanded(child: _item(destination)),
          ],
        ),
      ),
    ),
  );

  Widget _item(SiniearDestination destination) {
    final selected = destination == selectedDestination;
    final color = selected ? SiniearColors.text : SiniearColors.navInactive;
    return Semantics(
      selected: selected,
      button: true,
      label: destination.label,
      excludeSemantics: true,
      onTap: () => onDestinationSelected(destination),
      child: Material(
        color: selected ? SiniearColors.tint : SiniearColors.background,
        borderRadius: SiniearRadii.control,
        child: InkWell(
          borderRadius: SiniearRadii.control,
          onTap: () => onDestinationSelected(destination),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.all(SiniearSpacing.small),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SvgPicture.asset(
                    'assets/icons/${destination.asset}.svg',
                    width: 24,
                    height: 24,
                    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(height: SiniearSpacing.small),
                  Text(
                    destination.label,
                    style: SiniearTypography.regular.copyWith(color: color),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
