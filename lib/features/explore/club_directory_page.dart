import 'package:flutter/material.dart';
import '../../design_system/design_system.dart';
import '../../api/api_meeting_repository.dart';
import '../meetings/meeting_repository.dart';
import 'club_detail_page.dart';
import 'club_management_page.dart';
import 'club_management_repository.dart';
import 'club_meetings_data.dart';
import 'explore_data.dart';
import 'explore_page.dart';
import '../../api/api_pages.dart';
import '../../api/api_search.dart';
import '../../api/api_search_page.dart';
import '../meetings/meeting_navigation.dart';

class ClubDirectoryPage extends StatefulWidget {
  const ClubDirectoryPage({
    super.key,
    required this.data,
    this.repository,
    this.initialQuery = '',
    this.publicClubs,
  });
  final ClubMeetingsData data;
  final MeetingRepository? repository;
  final String initialQuery;
  final List<ClubMembership>? publicClubs;
  @override
  State<ClubDirectoryPage> createState() => _ClubDirectoryPageState();
}

class _ClubDirectoryPageState extends State<ClubDirectoryPage> {
  late final _search = TextEditingController(text: widget.initialQuery);
  MeetingInterest _interest = MeetingInterest.all;
  MeetingRepository? _repository;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _repository ??=
        widget.repository ??
        MeetingRepositoryScope.maybeOf(context) ??
        InMemoryMeetingRepository(memberships: () => widget.data.memberships);
  }

  final _pending = <String>{};
  final _createdClubs = <ClubMembership>[];
  Future<void> _createClub() async {
    final management = LocalClubManagementRepository();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ClubManagementPage(
          repository: management,
          meetingRepository: _repository,
          initialStage: ClubManagementStage.create,
        ),
      ),
    );
    if (mounted && management.created && !management.group.closed) {
      setState(() => _createdClubs.add(management.group.membership));
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = _repository!;
    final remote = repo is ApiMeetingRepository ? repo : null;
    if (remote != null) {
      return ApiSearchPage(
        repository: remote,
        initialKind: SearchKind.groups,
        initialQuery: widget.initialQuery,
      );
    }
    final clubs =
        widget.publicClubs ??
        [
          ...widget.data.memberships,
          ..._createdClubs,
          const ClubMembership(
            id: 'new-walking',
            name: '새봄 걷기 동호회',
            filterLabel: '새봄 걷기',
            description:
                '매주 동네 공원을 천천히 걸어요\n반복해서 만나며 이웃과 친해져요\n처음 오시는 분도 환영합니다',
            memberSummary: '회원 32명 · 매주 목요일',
          ),
        ];
    final matches = clubs
        .where(
          (c) =>
              '${c.name} ${c.interest} ${c.region}'.toLowerCase().contains(
                _search.text.trim().toLowerCase(),
              ) &&
              (_interest == MeetingInterest.all ||
                  c.interest.contains(_interest.label)),
        )
        .toList();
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
                    label: const Text('가입 동호회 모임으로 돌아가기'),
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
                const Text('동호회 검색', style: SiniearTypography.formTitle),
                const SizedBox(height: 24),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final buttons = [
                      SiniearChoiceButton(
                        label: '번개모임',
                        selected: false,
                        formTypography: true,
                        onPressed: () => Navigator.pushReplacement(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => remote != null
                                ? ApiExplorePage(repository: remote)
                                : MeetingRepositoryScope(
                                    repository: repo,
                                    child: ExplorePage(clubData: widget.data),
                                  ),
                          ),
                        ),
                      ),
                      SiniearChoiceButton(
                        label: '동호회',
                        selected: true,
                        formTypography: true,
                        onPressed: () {},
                      ),
                    ];
                    if (MediaQuery.textScalerOf(context).scale(24) > 32) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          buttons[0],
                          const SizedBox(height: 16),
                          buttons[1],
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: buttons[0]),
                        const SizedBox(width: 16),
                        Expanded(child: buttons[1]),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 24),
                SiniearFilterRow(
                  children: [
                    for (final interest in MeetingInterest.values)
                      SiniearChoiceButton(
                        label: interest.label,
                        selected: interest == _interest,
                        textStyle: SiniearTypography.medium,
                        onPressed: () => setState(() => _interest = interest),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  style: SiniearTypography.formRegular,
                  decoration: InputDecoration(
                    hintText: '동호회 이름이나 관심사 검색',
                    hintStyle: SiniearTypography.formRegular.copyWith(
                      color: SiniearColors.navInactive,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text('검색 결과', style: SiniearTypography.formMedium),
                const SizedBox(height: 16),
                if (matches.isEmpty)
                  const Text(
                    '검색 조건에 맞는 동호회가 없어요.',
                    style: SiniearTypography.formRegular,
                  ),
                for (final club in matches) ...[
                  SiniearMeetingCard.club(
                    category: '${club.interest} · ${club.region}',
                    title: club.name,
                    when: club.description,
                    where: club.memberSummary ?? '동호회 상세 보기',
                    onTap: () {
                      final mine = [
                        ...widget.data.memberships,
                        ..._createdClubs,
                      ].where((c) => c.id == club.id).firstOrNull;
                      final status =
                          mine?.status == ClubMembershipStatus.approved
                          ? (mine!.role == ClubRole.leader
                                ? ClubDetailStatus.leader
                                : ClubDetailStatus.member)
                          : _pending.contains(club.id) ||
                                mine?.status == ClubMembershipStatus.pending
                          ? ClubDetailStatus.pending
                          : ClubDetailStatus.visitor;
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => ClubDetailPage(
                            club: club,
                            status: status,
                            data: widget.data,
                            repository: repo,
                            onJoinRequested: () => _pending.add(club.id),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                ],
                SiniearButton(
                  label: '동호회 만들기',
                  formTypography: true,
                  onPressed: _createClub,
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: MeetingNavigation(repository: repo),
    );
  }
}
