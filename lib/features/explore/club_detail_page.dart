import 'package:flutter/material.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import '../meetings/meeting_create_page.dart';
import '../meetings/meeting_detail_page.dart';
import '../meetings/meeting_data.dart';
import '../meetings/meeting_repository.dart';
import '../../api/api_meeting_repository.dart';
import 'club_meetings_data.dart';
import 'club_badge_page.dart';
import 'club_badge_repository.dart';

enum ClubDetailStatus { visitor, pending, member, leader }

MeetingDetail detailForClubMeeting(ClubMeeting meeting, ClubMembership club) =>
    MeetingDetail(
      id: meeting.id,
      title: meeting.title,
      category: '${club.interest} · 모집 중',
      when: meeting.when,
      location: meeting.location,
      participants: meeting.participants,
      capacity: 8,
      clubId: club.id,
      clubName: club.name,
      summary: MeetingDetail.sample.summary,
      description: MeetingDetail.sample.description,
      organizer: MeetingDetail.sample.organizer,
      organizerInfo: MeetingDetail.sample.organizerInfo,
    );

class ClubDetailPage extends StatefulWidget {
  const ClubDetailPage({
    super.key,
    required this.club,
    required this.status,
    this.data = ClubMeetingsData.sample,
    this.repository,
    this.onJoinRequested,
    this.badgeRepository,
  });
  final ClubMembership club;
  final ClubDetailStatus status;
  final ClubMeetingsData data;
  final MeetingRepository? repository;
  final VoidCallback? onJoinRequested;
  final ClubBadgeRepository? badgeRepository;
  @override
  State<ClubDetailPage> createState() => _ClubDetailPageState();
}

class _ClubDetailPageState extends State<ClubDetailPage> {
  late ClubDetailStatus _status = widget.status;
  MeetingRepository? _repository;
  ClubBadgeRepository? _badges;
  Future<void> _manageBadge() async {
    if (_status != ClubDetailStatus.leader) return;
    final remote = _repository is ApiMeetingRepository
        ? _repository! as ApiMeetingRepository
        : null;
    final badges = _badges ??=
        widget.badgeRepository ??
        (remote == null
            ? LocalClubBadgeRepository(
                groupId: widget.club.id,
                name: widget.club.name,
              )
            : ApiClubBadgeRepository(remote.api, widget.club.id));
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        settings: RouteSettings(name: '/clubs/${widget.club.id}/badge'),
        builder: (_) => ClubBadgePage(repository: badges),
      ),
    );
    if (!mounted || changed != true || remote == null) return;
    try {
      final group = await badges.load();
      if (mounted) {
        setState(
          () => remote.groups = [
            ...remote.groups.where((g) => g['id'] != group.id),
            group.values,
          ],
        );
      }
    } on Object {
      if (mounted) _notice('동호회 정보를 다시 불러와 주세요.');
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _repository ??=
        widget.repository ??
        MeetingRepositoryScope.maybeOf(context) ??
        InMemoryMeetingRepository(memberships: () => widget.data.memberships);
  }

  void _notice(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));
  Future<void> _create() async {
    await Navigator.push(
      context,
      MaterialPageRoute<MeetingDetail>(
        builder: (_) => MeetingCreatePage(
          clubId: widget.club.id,
          clubData: widget.data,
          repository: _repository,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final club = widget.club;
    final approved =
        _status == ClubDetailStatus.member ||
        _status == ClubDetailStatus.leader;
    final remote = _repository is ApiMeetingRepository
        ? _repository! as ApiMeetingRepository
        : null;
    final meetings = remote != null
        ? remote.meetings.where((m) => m.clubId == club.id).toList()
        : [
            for (final row in _repository!.createdMeetings)
              if (row.meeting.clubId == club.id) row.meeting,
            for (final meeting in widget.data.meetings.where(
              (m) => m.clubId == club.id,
            ))
              detailForClubMeeting(meeting, club),
          ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.chevron_left, size: 12),
                    label: Text(
                      _status == ClubDetailStatus.leader
                          ? '동호회 탐색으로 돌아가기'
                          : '동호회 검색으로 돌아가기',
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: SiniearColors.text,
                      textStyle: SiniearTypography.formRegular,
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 24),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text('동호회 상세', style: SiniearTypography.formTitle),
                const SizedBox(height: 24),
                SiniearSurface(
                  color: SiniearColors.tint,
                  bordered: false,
                  minHeight: 160,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${club.interest} · ${club.region}',
                        style: SiniearTypography.formRegular,
                      ),
                      const SizedBox(height: 8),
                      Text(club.name, style: SiniearTypography.formMedium),
                      const SizedBox(height: 8),
                      Text(
                        club.memberSummary ?? '동호회 회원들과 함께 활동해요',
                        style: SiniearTypography.formRegular,
                      ),
                      const SizedBox(height: 8),
                      Text(switch (_status) {
                        ClubDetailStatus.visitor => '회장 승인 후 회원으로 활동할 수 있어요',
                        ClubDetailStatus.pending => '가입 승인 대기 · 회장 확인 중',
                        ClubDetailStatus.member => '가입 완료 · 동호회 회원으로 활동 중',
                        ClubDetailStatus.leader => '나의 역할 · 동호회 모임장',
                      }, style: SiniearTypography.formRegular),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                if (_status == ClubDetailStatus.leader) ...[
                  SiniearButton(
                    label: '배지 이미지 관리',
                    formTypography: true,
                    variant: SiniearButtonVariant.secondary,
                    onPressed: _manageBadge,
                  ),
                  const SizedBox(height: 24),
                ],
                const Text('어떤 동호회인가요?', style: SiniearTypography.formMedium),
                const SizedBox(height: 16),
                Text(club.description, style: SiniearTypography.formRegular),
                const SizedBox(height: 24),
                _noticeCard(
                  '함께하는 약속',
                  '신이어 닉네임으로 함께 활동해요\n서로 배려하고 모임 약속을 지켜요',
                  SiniearColors.soft,
                ),
                const SizedBox(height: 24),
                if (approved) ...[
                  const Text('동호회 모임 일정', style: SiniearTypography.formMedium),
                  const SizedBox(height: 16),
                  if (meetings.isEmpty)
                    const Text(
                      '예정된 모임이 없어요.',
                      style: SiniearTypography.formRegular,
                    ),
                  for (final meeting in meetings) ...[
                    SiniearMeetingCard.club(
                      category: '회원 전용 · 참가 모집',
                      title: meeting.title,
                      when: meeting.when,
                      where:
                          '${meeting.location} · 회원 ${_repository!.read(meeting).participants}명 참여',
                      onTap: () => MeetingDetailPage.open(
                        context,
                        meeting,
                        repository: _repository,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ] else
                  _noticeCard(
                    _status == ClubDetailStatus.pending
                        ? '가입 신청을 보냈어요'
                        : '회장 승인 후 함께 만나요',
                    _status == ClubDetailStatus.pending
                        ? '회장이 신청을 확인하고 있어요\n승인 전에는 모임 참여·생성을 할 수 없어요'
                        : '가입 신청을 보내면 회장이 확인해요\n승인된 뒤 회원 전용 모임에 참여해요',
                    SiniearColors.tint,
                  ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: SiniearButton(
            formTypography: true,
            label: approved
                ? '동호회 모임 만들기'
                : _status == ClubDetailStatus.pending
                ? '가입 승인 대기 중'
                : '동호회 가입 신청하기',
            onPressed: _status == ClubDetailStatus.pending
                ? null
                : approved
                ? _create
                : () {
                    if (_repository!.isRemote) {
                      _notice('동호회 가입·승인 API 연동이 필요해요. 가입 신청은 아직 전송되지 않았어요.');
                      return;
                    }
                    setState(() => _status = ClubDetailStatus.pending);
                    widget.onJoinRequested?.call();
                  },
          ),
        ),
      ),
    );
  }

  Widget _noticeCard(String title, String body, Color color) => SiniearSurface(
    color: color,
    bordered: false,
    minHeight: 128,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: SiniearTypography.formMedium),
        const SizedBox(height: 16),
        Text(body, style: SiniearTypography.formRegular),
      ],
    ),
  );
}
