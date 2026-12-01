import 'package:flutter/material.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';

/// An award verified against the member's current titles.
class NewTitleNotice {
  const NewTitleNotice({
    required this.membershipId,
    required this.titleId,
    this.showPopup = true,
  });
  final String membershipId, titleId;
  final bool showPopup;
}

enum NewTitleAction { viewTitles, later }

Future<NewTitleAction?> showNewTitleDialog(
  BuildContext context, {
  required String groupName,
  required String title,
  String? tier,
}) => showDialog<NewTitleAction>(
  context: context,
  barrierDismissible: false,
  builder: (_) =>
      NewTitleDialog(groupName: groupName, title: title, tier: tier),
);

/// O01, using the existing form typography, buttons and color tokens.
class NewTitleDialog extends StatelessWidget {
  const NewTitleDialog({
    super.key,
    required this.groupName,
    required this.title,
    this.tier,
  });
  final String groupName, title;
  final String? tier;
  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
    backgroundColor: SiniearColors.background,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 352),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              namesRoute: true,
              header: true,
              child: const Text(
                '새 칭호를 받았어요',
                textAlign: TextAlign.center,
                style: SiniearTypography.formMedium,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              groupName,
              textAlign: TextAlign.center,
              style: SiniearTypography.formRegular,
            ),
            const SizedBox(height: 24),
            Container(
              key: const ValueKey('new-title-award'),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              decoration: const BoxDecoration(
                color: SiniearColors.tint,
                borderRadius: SiniearRadii.control,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SiniearActivityTitle(
                    title: title,
                    tier: tier,
                    center: true,
                    style: SiniearTypography.formMedium,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '받은 칭호 목록에 추가됐어요',
                    textAlign: TextAlign.center,
                    style: SiniearTypography.formRegular,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              '명함 꾸미기에서 대표 칭호로\n선택할 수 있어요',
              textAlign: TextAlign.center,
              style: SiniearTypography.formRegular,
            ),
            const SizedBox(height: 24),
            SiniearButton(
              label: '받은 칭호 보기',
              formTypography: true,
              onPressed: () =>
                  Navigator.pop(context, NewTitleAction.viewTitles),
            ),
            const SizedBox(height: 8),
            SiniearButton(
              label: '나중에',
              formTypography: true,
              variant: SiniearButtonVariant.secondary,
              onPressed: () => Navigator.pop(context, NewTitleAction.later),
            ),
          ],
        ),
      ),
    ),
  );
}
