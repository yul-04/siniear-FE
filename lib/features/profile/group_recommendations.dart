import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../api/api_meeting_repository.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import '../explore/club_detail_page.dart';
import '../explore/club_meetings_data.dart';

class RecommendedGroup {
  RecommendedGroup(Map<String, dynamic> data)
    : group = Map<String, dynamic>.unmodifiable(data['group'] as Map),
      reasons = List<String>.unmodifiable(
        (data['reasons'] as List).cast<String>(),
      ) {
    if (group['id'] is! String || group['name'] is! String) {
      throw const ApiException('동호회 추천 응답을 확인해 주세요.');
    }
  }
  final Map<String, dynamic> group;
  final List<String> reasons;
  String get id => group['id'] as String;
}

abstract class GroupRecommendationsRepository {
  String get account;
  Future<List<RecommendedGroup>> load();
  Future<void> open(BuildContext context, RecommendedGroup group);
}

class ApiGroupRecommendationsRepository extends GroupRecommendationsRepository {
  ApiGroupRecommendationsRepository(this.meetings);
  final ApiMeetingRepository meetings;
  ApiClient get api => meetings.api;
  @override
  String get account => '${api.config.userId}/${api.config.seniorId}';
  @override
  Future<List<RecommendedGroup>> load() async {
    final original = account;
    final data = await api.request(
      'GET',
      'me/group-recommendations',
      query: {'limit': '3'},
    );
    if (original != account) throw const ApiException('계정이 변경됐어요. 다시 조회해 주세요.');
    final seen = <String>{};
    return [
      for (final row in data['items'] as List)
        RecommendedGroup(Map<String, dynamic>.from(row as Map)),
    ].where((group) => seen.add(group.id)).toList();
  }

  @override
  Future<void> open(
    BuildContext context,
    RecommendedGroup recommendation,
  ) async {
    final original = account;
    final data = Map<String, dynamic>.from(
      await api.request('GET', 'groups/${recommendation.id}') as Map,
    );
    if (data['id'] != recommendation.id) {
      throw const ApiException('동호회 정보를 다시 확인해 주세요.');
    }
    if (!context.mounted || original != account) return;
    final status = switch (data['my_membership_status']) {
      'owner' => ClubDetailStatus.leader,
      'member' => ClubDetailStatus.member,
      'pending' => ClubDetailStatus.pending,
      _ => ClubDetailStatus.visitor,
    };
    meetings.groups = [
      ...meetings.groups.where((g) => g['id'] != recommendation.id),
      data,
    ];
    if (status == ClubDetailStatus.member ||
        status == ClubDetailStatus.leader) {
      final rows = await api.all(
        'meetings',
        query: {'group_id': recommendation.id},
      );
      if (!context.mounted || original != account) return;
      meetings.meetings = [
        ...meetings.meetings.where((m) => m.clubId != recommendation.id),
        ...rows.map(meetings.decodeMeeting),
      ];
    }
    if (!context.mounted || original != account) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ClubDetailPage(
          club: ClubMembership(
            id: data['id'] as String,
            name: data['name'] as String,
            filterLabel: data['name'] as String,
            description: data['description'] as String,
            interest: (data['interests'] as List).join(' · '),
            region: meetings.regionLabel(data['region_code'] as String),
            memberSummary: '회원 ${data['member_count']}명',
            role: status == ClubDetailStatus.leader
                ? ClubRole.leader
                : ClubRole.member,
          ),
          status: status,
          repository: meetings,
          data: const ClubMeetingsData(memberships: [], meetings: []),
        ),
      ),
    );
  }
}

class GroupRecommendationsSection extends StatefulWidget {
  const GroupRecommendationsSection({super.key, required this.repository});
  final GroupRecommendationsRepository repository;
  @override
  State<GroupRecommendationsSection> createState() =>
      _GroupRecommendationsSectionState();
}

class _GroupRecommendationsSectionState
    extends State<GroupRecommendationsSection> {
  List<RecommendedGroup> _groups = [];
  bool _loading = true, _opening = false;
  String? _error;
  int _request = 0;
  late String _account;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant GroupRecommendationsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository ||
        _account != widget.repository.account) {
      _load();
    }
  }

  Future<void> _load() async {
    final request = ++_request;
    _account = widget.repository.account;
    setState(() {
      _loading = true;
      _error = null;
      _groups = [];
    });
    try {
      final groups = await widget.repository.load();
      if (mounted &&
          request == _request &&
          _account == widget.repository.account) {
        setState(() => _groups = groups);
      }
    } on Object catch (e) {
      if (mounted && request == _request) {
        setState(
          () => _error = e is ApiException ? e.message : '추천 동호회를 불러오지 못했어요.',
        );
      }
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  Future<void> _open(RecommendedGroup group) async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _error = null;
    });
    try {
      await widget.repository.open(context, group);
      if (mounted) await _load();
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ApiException ? e.message : '동호회를 열지 못했어요.',
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 24),
      const Text('이런 동호회는 어때요?', style: SiniearTypography.formMedium),
      const SizedBox(height: 8),
      const Text('저장한 프로필을 바탕으로 추천했어요.', style: SiniearTypography.formRegular),
      const SizedBox(height: 16),
      if (_loading)
        const Center(child: CircularProgressIndicator())
      else if (_groups.isEmpty && _error == null)
        const Text(
          '아직 추천할 동호회가 없어요. 모임 탐색에서 다른 이웃을 찾아보세요.',
          style: SiniearTypography.formRegular,
        ),
      for (final group in _groups) ...[
        AbsorbPointer(
          absorbing: _opening,
          child: SiniearCardLink(
            label: group.group['name'] as String,
            help: group.reasons.isEmpty
                ? group.group['description'] as String? ?? ''
                : group.reasons.join(' · '),
            onTap: () => _open(group),
          ),
        ),
        const SizedBox(height: 16),
      ],
      if (_error != null) ...[
        Text(_error!, style: SiniearTypography.formRegular),
        TextButton(
          onPressed: _loading || _opening ? null : _load,
          child: const Text('추천 다시 불러오기'),
        ),
      ],
    ],
  );
}
