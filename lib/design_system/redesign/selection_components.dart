import 'package:flutter/material.dart';
import '../design_system.dart';
import 'icons.dart';
import 'activity_title.dart';

class SiniearVisibilityToggle extends StatelessWidget {
  const SiniearVisibilityToggle({
    super.key,
    required this.isPublic,
    required this.onChanged,
  });
  final bool isPublic;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => Semantics(
    toggled: isPublic,
    child: SizedBox(
      width: 96,
      child: SiniearButton(
        label: isPublic ? '공개' : '비공개',
        formTypography: true,
        variant: isPublic
            ? SiniearButtonVariant.primary
            : SiniearButtonVariant.secondary,
        onPressed: () => onChanged(!isPublic),
        borderRadius: SiniearRadii.field,
      ),
    ),
  );
}

class SiniearActivityTitleOption extends StatelessWidget {
  const SiniearActivityTitleOption({
    super.key,
    required this.label,
    this.tier,
    required this.selected,
    required this.onPressed,
  });
  final String label;
  final String? tier;
  final bool selected;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    inMutuallyExclusiveGroup: true,
    child: OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(double.infinity, 56),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        backgroundColor: selected
            ? SiniearColors.tint
            : SiniearColors.background,
        side: BorderSide(
          color: selected ? SiniearColors.primary : SiniearColors.border,
        ),
        shape: const RoundedRectangleBorder(borderRadius: SiniearRadii.field),
      ),
      child: Row(
        children: [
          SiniearRedesignSvg(
            selected
                ? SiniearRedesignIcon.radioOn
                : SiniearRedesignIcon.radioOff,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SiniearActivityTitle(title: label, tier: tier),
          ),
        ],
      ),
    ),
  );
}

class SiniearActivityTitleSelector extends StatelessWidget {
  const SiniearActivityTitleSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });
  final List<String> options;
  final String? selected;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < options.length; i++) ...[
        if (i != 0) const SizedBox(height: 8),
        SiniearActivityTitleOption(
          label: options[i],
          selected: options[i] == selected,
          onPressed: () => onChanged(options[i]),
        ),
      ],
    ],
  );
}

/// Exact ellipse fills from Figma 253:1714. Drawn as stateful UI shapes so
/// a selected green ring is never baked into an unselected green swatch.
enum SiniearCardColor {
  red('빨강', Color(0xFF9F3038), Color(0xFF9F3038)),
  blue('파랑', Color(0xFF24558A), Color(0xFF24558A)),
  green('초록', SiniearColors.primary, SiniearColors.primary),
  purple('보라', Color(0xFF6B428F), Color(0xFF6B428F)),
  pink('핑크', Color(0xFFA13F6D), Color(0xFFA13F6D));

  const SiniearCardColor(this.label, this.color, this.outline);
  final String label;
  final Color color;
  final Color outline;
}

class SiniearCardColorSelector extends StatelessWidget {
  const SiniearCardColorSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });
  final SiniearCardColor selected;
  final ValueChanged<SiniearCardColor> onChanged;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      const Text('명함 색상', style: SiniearTypography.formMedium),
      const SizedBox(height: 8),
      SiniearFilterRow(
        children: [
          for (final color in SiniearCardColor.values)
            Semantics(
              label: color.label,
              selected: selected == color,
              button: true,
              inMutuallyExclusiveGroup: true,
              child: SizedBox(
                width: 64,
                height: 48,
                child: InkWell(
                  onTap: () => onChanged(color),
                  borderRadius: BorderRadius.circular(24),
                  child: Center(
                    child: Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: selected == color
                            ? Border.all(color: color.outline, width: 2)
                            : null,
                      ),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color.color,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ],
  );
}
