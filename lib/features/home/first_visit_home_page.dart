import 'package:flutter/material.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import '../settings/settings_page.dart';

/// N00-A: welcome home shown immediately after the initial profile is saved.
class FirstVisitHomePage extends StatelessWidget {
  const FirstVisitHomePage({
    super.key,
    required this.nickname,
    required this.region,
    this.onAiProfile,
    this.onManualProfile,
    this.onMeetings,
    this.onSettings,
    this.onCards,
    this.onProfile,
  });
  final String nickname;
  final String region;
  final VoidCallback? onAiProfile,
      onManualProfile,
      onMeetings,
      onSettings,
      onCards,
      onProfile;

  void _upcoming(BuildContext context, String feature) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('$feature 화면을 준비하고 있어요.')));
  void _meetings(BuildContext context) {
    if (onMeetings != null) {
      onMeetings!();
    } else {
      Navigator.pushNamed(context, '/my-meetings');
    }
  }

  void _select(BuildContext context, SiniearProfileDestination destination) {
    switch (destination) {
      case SiniearProfileDestination.home:
        break;
      case SiniearProfileDestination.meetings:
        _meetings(context);
      case SiniearProfileDestination.cards:
        (onCards ?? () => _upcoming(context, '명함첩'))();
      case SiniearProfileDestination.profile:
        (onProfile ?? () => _upcoming(context, '내 프로필'))();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            children: [
              SiniearPageHeader(
                contextLabel: '$nickname님, 반가워요',
                title: '신이어',
                formTypography: true,
                settingsTop: 24,
                onSettings: onSettings ?? () => openSettings(context),
              ),
              const SizedBox(height: 24),
              SiniearSurface(
                key: const ValueKey('first-visit-profile-guide'),
                color: SiniearColors.tint,
                bordered: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '처음 오셨네요',
                      style: SiniearTypography.formRegular.copyWith(
                        color: SiniearColors.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      '나를 소개하고\n첫 명함을 만들어보세요',
                      style: SiniearTypography.formMedium,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      '어떤 일을 해왔고 무엇을 좋아하는지\n편하게 알려주세요',
                      style: SiniearTypography.formRegular,
                    ),
                    const SizedBox(height: 16),
                    SiniearButton(
                      label: 'AI와 이야기하며 만들기',
                      formTypography: true,
                      onPressed:
                          onAiProfile ?? () => _upcoming(context, 'AI 프로필 작성'),
                    ),
                    const SizedBox(height: 16),
                    SiniearButton(
                      label: '직접 작성하기',
                      formTypography: true,
                      variant: SiniearButtonVariant.secondary,
                      onPressed:
                          onManualProfile ??
                          () => _upcoming(context, '프로필 직접 작성'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SiniearSurface(
                key: const ValueKey('first-visit-meetings'),
                color: SiniearColors.soft,
                bordered: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('우리 동네 모임', style: SiniearTypography.formMedium),
                    const SizedBox(height: 16),
                    Text(
                      '$region의 이웃을 만나보세요',
                      style: SiniearTypography.formRegular,
                    ),
                    const SizedBox(height: 16),
                    SiniearButton(
                      label: '모임 둘러보기',
                      formTypography: true,
                      variant: SiniearButtonVariant.secondary,
                      onPressed: () => _meetings(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    bottomNavigationBar: Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SiniearProfileNavigation(
          selected: SiniearProfileDestination.home,
          dimInactiveLabels: true,
          roundedSelection: false,
          onSelected: (value) => _select(context, value),
        ),
      ),
    ),
  );
}
