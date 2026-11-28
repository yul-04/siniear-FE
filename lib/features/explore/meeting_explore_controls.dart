import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../design_system/design_system.dart';

/// Shared chrome for both meeting tabs, including API-backed search screens.
class MeetingExploreHeader extends StatelessWidget {
  const MeetingExploreHeader({
    super.key,
    required this.onMyMeetings,
    this.contextLabel = '우리 동네에서 함께해요',
  });
  final VoidCallback onMyMeetings;
  final String contextLabel;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(contextLabel, style: SiniearTypography.formRegular),
      const SizedBox(height: 8),
      Row(
        children: [
          const Expanded(
            child: Text('모임 탐색', style: SiniearTypography.formTitle),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: onMyMeetings,
            style: OutlinedButton.styleFrom(
              textStyle: SiniearTypography.formRegular,
              minimumSize: const Size(112, 40),
              shape: const RoundedRectangleBorder(
                borderRadius: SiniearRadii.field,
              ),
            ),
            child: const Text('내 모임'),
          ),
        ],
      ),
    ],
  );
}

class MeetingExploreTabs extends StatelessWidget {
  const MeetingExploreTabs({
    super.key,
    required this.clubsSelected,
    required this.onSelected,
  });
  final bool clubsSelected;
  final ValueChanged<bool> onSelected;
  @override
  Widget build(BuildContext context) {
    final buttons = [
      for (final clubs in [false, true])
        SiniearChoiceButton(
          label: clubs ? '동호회' : '번개모임',
          selected: clubsSelected == clubs,
          formTypography: true,
          onPressed: () => onSelected(clubs),
        ),
    ];
    if (MediaQuery.textScalerOf(context).scale(24) > 32) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [buttons[0], const SizedBox(height: 16), buttons[1]],
      );
    }
    return Row(
      children: [
        Expanded(child: buttons[0]),
        const SizedBox(width: 16),
        Expanded(child: buttons[1]),
      ],
    );
  }
}

/// Same visual search control: editable for meetings, opens public club search
/// for the joined-club tab. The latter never triggers a keyboard on the list.
class MeetingExploreSearch extends StatelessWidget {
  const MeetingExploreSearch({
    super.key,
    required this.hint,
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.onOpen,
    this.maxLength,
  });
  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged, onSubmitted;
  final VoidCallback? onClear, onOpen;
  final int? maxLength;
  Widget get _icon => SizedBox(
    width: 56,
    height: 56,
    child: Center(
      child: SvgPicture.asset(
        'assets/icons/explore_search.svg',
        width: 24,
        height: 24,
        excludeFromSemantics: true,
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    if (onOpen != null) {
      return Semantics(
        button: true,
        child: Material(
          color: SiniearColors.soft,
          borderRadius: SiniearRadii.control,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onOpen,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Row(
                children: [
                  _icon,
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(0, 16, 16, 16),
                      child: Text(
                        hint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SiniearTypography.formRegular.copyWith(
                          color: SiniearColors.navInactive,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return TextField(
      controller: controller,
      onChanged: onChanged,
      onSubmitted: onSubmitted ?? (_) => FocusScope.of(context).unfocus(),
      style: SiniearTypography.formRegular,
      textInputAction: TextInputAction.search,
      maxLength: maxLength,
      decoration: InputDecoration(
        hintText: hint,
        counterText: '',
        hintStyle: SiniearTypography.formRegular.copyWith(
          color: SiniearColors.navInactive,
        ),
        filled: true,
        fillColor: SiniearColors.soft,
        contentPadding: const EdgeInsets.fromLTRB(0, 16, 16, 16),
        constraints: const BoxConstraints(minHeight: 56),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 56,
          minHeight: 56,
        ),
        prefixIcon: _icon,
        suffixIcon: controller?.text.isNotEmpty == true
            ? IconButton(
                tooltip: '검색어 지우기',
                onPressed: onClear,
                icon: const Icon(Icons.close),
              )
            : null,
        border: const OutlineInputBorder(
          borderRadius: SiniearRadii.control,
          borderSide: BorderSide.none,
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: SiniearRadii.control,
          borderSide: BorderSide.none,
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: SiniearRadii.control,
          borderSide: BorderSide(color: SiniearColors.primary, width: 2),
        ),
      ),
    );
  }
}
