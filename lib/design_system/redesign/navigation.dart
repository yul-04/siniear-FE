import 'package:flutter/material.dart';
import '../tokens.dart';
import 'icons.dart';

enum SiniearProfileDestination {
  home('홈', SiniearRedesignIcon.home),
  meetings('모임', SiniearRedesignIcon.people),
  cards('명함첩', SiniearRedesignIcon.cards),
  profile('내 프로필', SiniearRedesignIcon.profile);

  const SiniearProfileDestination(this.label, this.icon);
  final String label;
  final SiniearRedesignIcon icon;
}

class SiniearProfileNavigation extends StatelessWidget {
  const SiniearProfileNavigation({
    super.key,
    required this.selected,
    required this.onSelected,
    this.dimInactiveLabels = false,
    this.roundedSelection = true,
  });
  final SiniearProfileDestination selected;
  final ValueChanged<SiniearProfileDestination> onSelected;
  final bool dimInactiveLabels;
  final bool roundedSelection;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: SiniearColors.background,
      border: Border.all(color: SiniearColors.border),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final destination in SiniearProfileDestination.values)
              Expanded(
                child: Semantics(
                  selected: selected == destination,
                  button: true,
                  child: Material(
                    color: selected == destination
                        ? SiniearColors.tint
                        : SiniearColors.background,
                    borderRadius: roundedSelection
                        ? SiniearRadii.control
                        : BorderRadius.zero,
                    child: InkWell(
                      borderRadius: roundedSelection
                          ? SiniearRadii.control
                          : BorderRadius.zero,
                      onTap: () => onSelected(destination),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 72),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SiniearRedesignSvg(
                                destination.icon,
                                color: selected == destination
                                    ? SiniearColors.text
                                    : SiniearColors.navInactive,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                destination.label,
                                textAlign: TextAlign.center,
                                style: SiniearTypography.formRegular.copyWith(
                                  color:
                                      dimInactiveLabels &&
                                          selected != destination
                                      ? SiniearColors.navInactive
                                      : SiniearColors.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
