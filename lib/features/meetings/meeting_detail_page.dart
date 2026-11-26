import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../design_system/design_system.dart';
import 'meeting_data.dart';
import 'meeting_controller.dart';
import 'meeting_repository.dart';
import 'meeting_registration_panel.dart';
import 'meeting_comments.dart';
import 'meeting_navigation.dart';

class MeetingDetailPage extends StatefulWidget {
  const MeetingDetailPage({
    super.key,
    this.meeting = MeetingDetail.sample,
    this.repository,
  });
  final MeetingDetail meeting;
  final MeetingRepository? repository;

  static Future<void> open(
    BuildContext context,
    MeetingDetail meeting, {
    MeetingRepository? repository,
  }) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      settings: RouteSettings(name: '/meeting/${meeting.id}'),
      builder: (_) => MeetingDetailPage(
        meeting: meeting,
        repository: repository ?? MeetingRepositoryScope.maybeOf(context),
      ),
    ),
  );

  @override
  State<MeetingDetailPage> createState() => _MeetingDetailPageState();
}

class _MeetingDetailPageState extends State<MeetingDetailPage> {
  MeetingController? _controller;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= MeetingController(
      widget.repository ??
          MeetingRepositoryScope.maybeOf(context) ??
          InMemoryMeetingRepository(),
      widget.meeting,
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _explore() {
    final hasExploreRoute =
        context
            .findAncestorWidgetOfExactType<MaterialApp>()
            ?.routes
            ?.containsKey('/explore') ??
        false;
    final navigator = Navigator.of(context);
    var found = false;
    navigator.popUntil((route) {
      found =
          route.settings.name == '/explore' || route.settings.name == '/clubs';
      return found || route.isFirst;
    });
    if (!found && hasExploreRoute) navigator.pushNamed('/explore');
  }

  void _upcoming(String title) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$title 화면을 준비하고 있어요.')));
  Future<void> _cancel() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) =>
          MeetingCancelDialog(meeting: _controller!.snapshot.meeting),
    );
    if (mounted && confirmed == true) {
      await _controller!.changeRegistration(cancel: true);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller!,
    builder: (context, _) {
      final controller = _controller!;
      if (controller.loading || controller.loadError != null) {
        return Scaffold(
          appBar: AppBar(title: const Text('모임 상세')),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: controller.loading
                  ? const CircularProgressIndicator()
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          controller.loadError!,
                          style: SiniearTypography.regular,
                        ),
                        const SizedBox(height: 16),
                        SiniearButton(
                          label: '다시 불러오기',
                          onPressed: controller.reload,
                        ),
                      ],
                    ),
            ),
          ),
        );
      }
      final meeting = controller.snapshot.meeting;
      final participants = controller.snapshot.participants;
      final remaining = (meeting.capacity - participants).clamp(
        0,
        meeting.capacity,
      );
      return AnnotatedRegion<SystemUiOverlayStyle>(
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
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                  children: [
                    SiniearPageHeader(
                      contextLabel: '모임 탐색으로 돌아가기',
                      title: meeting.title,
                      onSettings: () => _upcoming('설정'),
                      contextWidget: TextButton.icon(
                        onPressed: _explore,
                        icon: const Icon(Icons.chevron_left, size: 12),
                        label: const Text('모임 탐색으로 돌아가기'),
                        style: TextButton.styleFrom(
                          foregroundColor: SiniearColors.text,
                          textStyle: SiniearTypography.regular,
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 24),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (meeting.clubId != null) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: const BoxDecoration(
                          color: SiniearColors.tint,
                          borderRadius: SiniearRadii.control,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              meeting.clubName ?? '동호회 모임',
                              style: SiniearTypography.formRegular,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              '가입이 승인된 회원만 참여할 수 있어요',
                              style: SiniearTypography.formRegular,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Container(
                      constraints: const BoxConstraints(minHeight: 112),
                      padding: const EdgeInsets.all(16),
                      decoration: const BoxDecoration(
                        color: SiniearColors.tint,
                        borderRadius: SiniearRadii.control,
                      ),
                      child: Row(
                        children: [
                          const _DetailIcon('meeting_leaf', size: 64),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    meeting.category,
                                    style: SiniearTypography.regular,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    meeting.summary,
                                    style: SiniearTypography.regular,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _DetailsBox(
                      child: Column(
                        children: [
                          _InfoRow(
                            icon: 'meeting_calendar',
                            text: meeting.when,
                          ),
                          const SizedBox(height: 16),
                          _InfoRow(icon: 'pin', text: meeting.location),
                          const SizedBox(height: 16),
                          _InfoRow(
                            icon: 'meeting_people',
                            text: '$participants명 참여 · $remaining자리 남았어요',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('어떤 모임인가요?', style: SiniearTypography.medium),
                    const SizedBox(height: 16),
                    Text(meeting.description, style: SiniearTypography.regular),
                    const SizedBox(height: 16),
                    Container(
                      constraints: const BoxConstraints(minHeight: 80),
                      padding: const EdgeInsets.all(16),
                      decoration: const BoxDecoration(
                        color: SiniearColors.soft,
                        borderRadius: SiniearRadii.control,
                      ),
                      child: Row(
                        children: [
                          const _DetailIcon('meeting_author', size: 32),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${meeting.clubId == null ? '작성자' : '개설자'} ${meeting.organizer}',
                                  style: SiniearTypography.formRegular,
                                ),
                                Text(
                                  meeting.organizerInfo,
                                  style: SiniearTypography.regular,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (controller.repository.supportsComments)
                      MeetingComments(controller: controller),
                    const SizedBox(height: 16),
                    MeetingRegistrationPanel(
                      controller: controller,
                      onCancel: _cancel,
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
              child: MeetingNavigation(repository: controller.repository),
            ),
          ),
        ),
      );
    },
  );
}

class _DetailIcon extends StatelessWidget {
  const _DetailIcon(this.name, {this.size = 24});
  final String name;
  final double size;
  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/icons/$name.svg',
    width: size,
    height: size,
    excludeFromSemantics: true,
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});
  final String icon;
  final String text;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 32),
    child: Row(
      children: [
        _DetailIcon(icon),
        const SizedBox(width: 16),
        Expanded(child: Text(text, style: SiniearTypography.regular)),
      ],
    ),
  );
}

class _DetailsBox extends StatelessWidget {
  const _DetailsBox({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
    color: SiniearColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: SiniearRadii.control,
      side: BorderSide(color: SiniearColors.border),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(17, 17, 17, 15),
      child: child,
    ),
  );
}
