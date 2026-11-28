import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';

/// Temporary entry point for reviewing shared widgets before feature screens.
class CoreControlsPreviewPage extends StatefulWidget {
  const CoreControlsPreviewPage({super.key});

  @override
  State<CoreControlsPreviewPage> createState() =>
      _CoreControlsPreviewPageState();
}

class _CoreControlsPreviewPageState extends State<CoreControlsPreviewPage> {
  SiniearProfileDestination _destination = SiniearProfileDestination.home;
  final _formKey = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(SiniearSpacing.large),
              children: [
                const Text('신이어 · 공통 디자인', style: SiniearTypography.regular),
                const SizedBox(height: 8),
                const Text('함께하는 일상', style: SiniearTypography.title),
                const SizedBox(height: 24),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    for (final (label, color) in const [
                      ('기본', SiniearColors.primary),
                      ('강조 배경', SiniearColors.tint),
                      ('보조 배경', SiniearColors.soft),
                      ('테두리', SiniearColors.border),
                    ])
                      Column(
                        children: [
                          Container(
                            width: 64,
                            height: 32,
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: SiniearRadii.field,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(label),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                const Text('크고 또렷한 글씨', style: SiniearTypography.medium),
                const SizedBox(height: 8),
                const Text('오늘도 반가운 만남을 시작해 보세요.'),
                const SizedBox(height: 24),
                SiniearButton(
                  label: '확인',
                  onPressed: () {
                    if (_formKey.currentState!.validate()) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('입력한 내용을 확인했어요.')),
                      );
                    }
                  },
                ),
                const SizedBox(height: 16),
                SiniearButton(
                  label: '다시 입력하기',
                  variant: SiniearButtonVariant.secondary,
                  onPressed: () => _formKey.currentState!.reset(),
                ),
                const SizedBox(height: 16),
                const SiniearButton(label: '선택할 수 없어요', onPressed: null),
                const SizedBox(height: 24),
                SiniearTextField(
                  label: '모임 이름',
                  hintText: '모임 이름을 입력하세요',
                  textInputAction: TextInputAction.next,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? '모임 이름을 입력해 주세요.'
                      : null,
                ),
                const SizedBox(height: 16),
                const SiniearTextField(
                  label: '모임 소개',
                  hintText: '함께하고 싶은 이야기를 적어 주세요',
                  multiline: true,
                ),
                const SizedBox(height: 24),
                Text('선택한 메뉴: ${_destination.label}'),
              ],
            ),
          ),
        ),
      ),
    ),
    bottomNavigationBar: Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SiniearProfileNavigation(
          selected: _destination,
          onSelected: (value) => setState(() => _destination = value),
        ),
      ),
    ),
  );
}
