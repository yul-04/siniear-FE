import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../design_system/design_system.dart';
import 'home_data.dart';
import '../meetings/meeting_detail_page.dart';
import '../meetings/meeting_adapters.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    this.data = HomeData.sample,
    this.onAppointments,
    this.onRecommendation,
  });

  final HomeData data;
  final VoidCallback? onAppointments;
  final VoidCallback? onRecommendation;

  void _showUpcoming(BuildContext context, String title) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$title 화면을 준비하고 있어요.')));
  }

  void _onDestinationSelected(
    BuildContext context,
    SiniearDestination destination,
  ) {
    switch (destination) {
      case SiniearDestination.home:
        break;
      case SiniearDestination.meetings:
        if (onAppointments != null) {
          onAppointments!();
          return;
        }
        _showSummary(
          context,
          title: '오늘의 약속',
          name: data.appointmentTitle,
          when: data.appointmentTime,
          where: data.appointmentLocation,
        );
      case SiniearDestination.explore:
        Navigator.pushNamed(context, '/explore');
      case SiniearDestination.calls:
        Navigator.pushNamed(context, '/calls');
    }
  }

  void _showSummary(
    BuildContext context, {
    required String title,
    required String name,
    required String when,
    required String where,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: SiniearColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: SiniearTypography.regular),
              const SizedBox(height: 8),
              Text(name, style: SiniearTypography.medium),
              const SizedBox(height: 16),
              _InformationRow(asset: 'clock', text: when),
              const SizedBox(height: 8),
              _InformationRow(asset: 'pin', text: where),
              const SizedBox(height: 24),
              SiniearButton(
                label: '닫기',
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: SiniearColors.background,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
    child: Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              physics: onAppointments == null
                  ? null
                  : const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              children: [
                SiniearPageHeader(
                  contextLabel: '신이어  ·  ${data.region}',
                  title: '반가워요, ${data.nickname}님',
                  onSettings: () => _showUpcoming(context, '설정'),
                ),
                const SizedBox(height: 24),
                _TodayAppointment(
                  data: data,
                  onSchedule: () => _onDestinationSelected(
                    context,
                    SiniearDestination.meetings,
                  ),
                ),
                const SizedBox(height: 24),
                _QuickActions(
                  onExplore: () => Navigator.pushNamed(context, '/explore'),
                  onCalls: () => Navigator.pushNamed(context, '/calls'),
                ),
                const SizedBox(height: 24),
                if (data.hasRecommendation)
                  _Recommendation(
                    meeting: data.recommendation,
                    onMore: () => Navigator.pushNamed(context, '/explore'),
                    onMeeting:
                        onRecommendation ??
                        () => MeetingDetailPage.open(
                          context,
                          detailFromRecommendation(data.recommendation),
                        ),
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        '추천할 모임이 아직 없어요.',
                        style: SiniearTypography.medium,
                      ),
                      const SizedBox(height: 16),
                      SiniearButton(
                        label: '모임 찾아보기',
                        onPressed: () =>
                            Navigator.pushNamed(context, '/explore'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SiniearBottomNavigation(
            selectedDestination: SiniearDestination.home,
            onDestinationSelected: (value) =>
                _onDestinationSelected(context, value),
          ),
        ),
      ),
    ),
  );
}

class _TodayAppointment extends StatelessWidget {
  const _TodayAppointment({required this.data, required this.onSchedule});
  final HomeData data;
  final VoidCallback onSchedule;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: const BoxDecoration(
      color: SiniearColors.tint,
      borderRadius: SiniearRadii.control,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final stacked =
                constraints.maxWidth < 280 ||
                MediaQuery.textScalerOf(context).scale(16) > 20;
            if (stacked) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('오늘의 약속'),
                  const SizedBox(height: 8),
                  Text(data.today),
                ],
              );
            }
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [const Text('오늘의 약속'), Text(data.today)],
            );
          },
        ),
        const SizedBox(height: 8),
        Text(data.appointmentTitle, style: SiniearTypography.medium),
        const SizedBox(height: 8),
        _InformationRow(asset: 'clock', text: data.appointmentTime),
        const SizedBox(height: 8),
        _InformationRow(asset: 'pin', text: data.appointmentLocation),
        const SizedBox(height: 8),
        SiniearButton(label: '내 일정 확인하기', onPressed: onSchedule),
      ],
    ),
  );
}

class _InformationRow extends StatelessWidget {
  const _InformationRow({required this.asset, required this.text});
  final String asset;
  final String text;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 32),
    child: Row(
      children: [
        _HomeIcon(asset),
        const SizedBox(width: 16),
        Expanded(child: Text(text, style: SiniearTypography.regular)),
      ],
    ),
  );
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.onExplore, required this.onCalls});
  final VoidCallback onExplore;
  final VoidCallback onCalls;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final explore = _QuickAction(
        label: '모임 찾기',
        description: '가까운 이웃과 함께',
        asset: 'quick_search',
        onTap: onExplore,
      );
      final calls = _QuickAction(
        label: '안부전화',
        description: '따뜻한 안부 나누기',
        asset: 'quick_phone',
        onTap: onCalls,
      );
      if (constraints.maxWidth < 320 ||
          MediaQuery.textScalerOf(context).scale(16) > 20) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [explore, const SizedBox(height: 16), calls],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: explore),
          const SizedBox(width: 16),
          Expanded(child: calls),
        ],
      );
    },
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.label,
    required this.description,
    required this.asset,
    required this.onTap,
  });
  final String label;
  final String description;
  final String asset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: SiniearColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: SiniearRadii.control,
      side: BorderSide(color: SiniearColors.border),
    ),
    child: InkWell(
      borderRadius: SiniearRadii.control,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 136),
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _HomeIcon(asset),
              const SizedBox(height: 8),
              Text(label, style: SiniearTypography.medium),
              const SizedBox(height: 8),
              Text(description, style: SiniearTypography.regular),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Recommendation extends StatelessWidget {
  const _Recommendation({
    required this.meeting,
    required this.onMore,
    required this.onMeeting,
  });
  final MeetingSummary meeting;
  final VoidCallback onMore;
  final VoidCallback onMeeting;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Stack(
        clipBehavior: Clip.none,
        children: [
          const Padding(
            padding: EdgeInsets.only(right: 64),
            child: Text('이런 모임 어때요?', style: SiniearTypography.medium),
          ),
          Positioned(
            right: 0,
            top: -8,
            bottom: -8,
            child: SizedBox(
              width: 56,
              child: TextButton(
                onPressed: onMore,
                style: TextButton.styleFrom(
                  foregroundColor: SiniearColors.navInactive,
                  textStyle: SiniearTypography.regular,
                  minimumSize: const Size(48, 48),
                  padding: EdgeInsets.zero,
                  alignment: Alignment.centerRight,
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                child: const Text('더보기'),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      SiniearMeetingCard(
        category: meeting.category,
        title: meeting.title,
        when: meeting.when,
        where: meeting.where,
        onTap: onMeeting,
      ),
    ],
  );
}

class _HomeIcon extends StatelessWidget {
  const _HomeIcon(this.name);
  final String name;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/icons/$name.svg',
    width: 24,
    height: 24,
    excludeFromSemantics: true,
  );
}
