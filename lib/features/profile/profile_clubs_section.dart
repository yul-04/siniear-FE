import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../api/api_meeting_repository.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import '../auth/activity_region.dart';
import '../explore/club_detail_page.dart';
import '../explore/club_management_page.dart';
import '../explore/club_management_repository.dart';
import '../explore/club_meetings_data.dart';
import '../meetings/meeting_repository.dart';

/// N01 lists every approved membership, with an owner shortcut to M24.
class ProfileClubsSection extends StatefulWidget {
  const ProfileClubsSection({
    super.key,
    required this.repository,
    required this.data,
  });
  final MeetingRepository? repository;
  final ClubMeetingsData data;
  @override
  State<ProfileClubsSection> createState() => _ProfileClubsSectionState();
}

class _ProfileClubsSectionState extends State<ProfileClubsSection> {
  List<ClubMembership> _clubs = [];
  bool _loading = true, _opening = false;
  String? _error;
  ApiMeetingRepository? get _api => widget.repository is ApiMeetingRepository
      ? widget.repository as ApiMeetingRepository
      : null;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = _api;
      if (api != null) await api.refreshGroups();
      if (!mounted) return;
      setState(() => _clubs = (api?.joinedClubs ?? widget.data).approvedClubs);
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ApiException ? e.message : '가입한 동호회를 불러오지 못했어요.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(ClubMembership club) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final api = _api;
      final management = api != null
          ? ApiClubManagementRepository(api)
          : LocalClubManagementRepository(
              initialGroup: ManagedClub({
                'id': club.id,
                'name': club.name,
                'description': club.description,
                'region_code':
                    ActivityRegions.seoul
                        .where((r) => r.label == club.region)
                        .firstOrNull
                        ?.code ??
                    '11590',
                'region_label': club.region,
                'interests': [club.interest],
                'status': 'active',
                'my_membership_status': club.role == ClubRole.leader
                    ? 'owner'
                    : 'member',
                'owner_id': 'local',
              }),
            );
      final account = management.account;
      final group = await management.load(club.id);
      if (!mounted || account != management.account) return;
      if (group.owner) {
        if (api != null && group.values['owner_id'] != api.currentUserId) {
          throw const ApiException('동호회 회장만 관리할 수 있어요.', status: 403);
        }
        await Navigator.push<ManagedClub>(
          context,
          MaterialPageRoute<ManagedClub>(
            settings: const RouteSettings(name: '/profile/clubs/manage'),
            builder: (_) => ClubManagementPage(
              repository: management,
              manageBackLabel: '내 프로필로 돌아가기',
              groupId: group.id,
              meetingRepository: widget.repository,
            ),
          ),
        );
      } else {
        final status = switch (group.values['my_membership_status']) {
          'member' => ClubDetailStatus.member,
          'pending' => ClubDetailStatus.pending,
          _ => ClubDetailStatus.visitor,
        };
        if (api != null && status == ClubDetailStatus.member) {
          final schedules = await api.api.all(
            'meetings',
            query: {'group_id': group.id},
          );
          if (!mounted || account != management.account) return;
          api.meetings = [
            ...api.meetings.where((meeting) => meeting.clubId != group.id),
            ...schedules.map(api.decodeMeeting),
          ];
        }
        if (!mounted) return;
        await Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: '/profile/clubs/detail'),
            builder: (_) => ClubDetailPage(
              backLabel: '내 프로필로 돌아가기',
              club: ClubMembership(
                id: group.id,
                name: group.name,
                filterLabel: group.name,
                description: group.description,
                interest: group.interests.join(' · '),
                region: group.region,
                status: status == ClubDetailStatus.pending
                    ? ClubMembershipStatus.pending
                    : ClubMembershipStatus.approved,
              ),
              status: status,
              repository: widget.repository,
              data: widget.data,
            ),
          ),
        );
      }
      if (mounted && account == management.account) await _load();
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is ApiException ? e.message : '동호회를 열지 못했어요. 다시 시도해 주세요.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    key: const ValueKey('profile-clubs'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('동호회', style: SiniearTypography.formMedium),
      const SizedBox(height: 16),
      if (_loading)
        const Center(child: CircularProgressIndicator())
      else if (_error != null) ...[
        Text(_error!, style: SiniearTypography.formRegular),
        TextButton(onPressed: _load, child: const Text('동호회 다시 불러오기')),
      ] else if (_clubs.isEmpty)
        const Text('아직 가입한 동호회가 없어요.', style: SiniearTypography.formRegular)
      else
        for (var i = 0; i < _clubs.length; i++) ...[
          if (i != 0) const SizedBox(height: 16),
          IgnorePointer(
            ignoring: _opening,
            child: SiniearCardLink(
              key: ValueKey('profile-club-${_clubs[i].id}'),
              label: _clubs[i].name,
              help:
                  '${_clubs[i].interest} (${_clubs[i].role == ClubRole.leader ? '회장' : '회원'})',
              onTap: () => _open(_clubs[i]),
            ),
          ),
        ],
    ],
  );
}
