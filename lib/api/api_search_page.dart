import 'package:flutter/material.dart' hide SearchController;
import '../design_system/design_system.dart';
import '../features/explore/explore_data.dart';
import '../features/explore/club_detail_page.dart';
import '../features/explore/club_management_page.dart';
import '../features/explore/club_management_repository.dart';
import '../features/explore/club_meetings_data.dart';
import '../features/meetings/meeting_navigation.dart';
import '../features/meetings/meeting_create_page.dart';
import '../features/meetings/meeting_detail_page.dart';
import 'api_client.dart';
import 'api_meeting_repository.dart';
import 'api_search.dart';
import 'api_pages.dart';
import '../features/explore/explore_page.dart' show ExploreTab;

/// Existing search controls with server filtering, region metadata and paging.
class ApiSearchPage extends StatefulWidget {
  const ApiSearchPage({
    super.key,
    required this.repository,
    this.initialKind = SearchKind.meetings,
    this.initialQuery = '',
  });
  final ApiMeetingRepository repository;
  final SearchKind initialKind;
  final String initialQuery;
  @override
  State<ApiSearchPage> createState() => _ApiSearchPageState();
}

class _ApiSearchPageState extends State<ApiSearchPage> {
  late SearchController _controller;
  late final _text = TextEditingController(text: widget.initialQuery);
  late String _account;
  bool _opening = false;
  @override
  void initState() {
    super.initState();
    _init();
  }

  void _init() {
    final repo = ApiSearchRepository(widget.repository.api);
    _account = repo.account;
    _controller = SearchController(repo, kind: widget.initialKind)
      ..addListener(_changed);
    _controller.change(keyword: _text.text);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant ApiSearchPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.repository != oldWidget.repository ||
        _account != ApiSearchRepository(widget.repository.api).account) {
      _controller.dispose();
      _text.clear();
      _init();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _text.dispose();
    super.dispose();
  }

  String _region(Map<String, dynamic> row) =>
      _controller.page!.regionName(row['region_code'] as String);
  ClubMembership _club(Map<String, dynamic> row, SearchPageData? page) =>
      ClubMembership(
        id: row['id'] as String,
        name: row['name'] as String,
        filterLabel: row['name'] as String,
        interest: (row['interests'] as List).join(' · '),
        region:
            page?.regionName(row['region_code'] as String) ??
            widget.repository.regionLabel(row['region_code'] as String),
        description: row['description'] as String,
        memberSummary: "회원 ${row['member_count']}명",
        role: row['my_membership_status'] == 'owner'
            ? ClubRole.leader
            : ClubRole.member,
      );
  Future<void> _open(Map<String, dynamic> row) async {
    if (_opening) return;
    setState(() => _opening = true);
    final kind = _controller.kind, page = _controller.page;
    final account = _account;
    try {
      final repo = widget.repository;
      if (kind == SearchKind.meetings) {
        final detail = repo.decodeMeeting(row);
        if (!mounted || account != ApiSearchRepository(repo.api).account) {
          return;
        }
        await MeetingDetailPage.open(context, detail, repository: repo);
      } else {
        // Search membership status can change before the card is opened.
        final data = Map<String, dynamic>.from(
          await repo.api.request('GET', 'groups/${row['id']}') as Map,
        );
        if (data['id'] != row['id']) {
          throw const ApiException('동호회 정보를 다시 확인해 주세요.');
        }
        if (!mounted || account != ApiSearchRepository(repo.api).account) {
          return;
        }
        repo.groups = [
          ...repo.groups.where((g) => g['id'] != data['id']),
          data,
        ];
        final status = switch (data['my_membership_status']) {
          'owner' => ClubDetailStatus.leader,
          'member' => ClubDetailStatus.member,
          'pending' => ClubDetailStatus.pending,
          _ => ClubDetailStatus.visitor,
        };
        if (status == ClubDetailStatus.member ||
            status == ClubDetailStatus.leader) {
          final schedules = await repo.api.all(
            'meetings',
            query: {'group_id': data['id'] as String},
          );
          if (!mounted || account != ApiSearchRepository(repo.api).account) {
            return;
          }
          repo.meetings = [
            ...repo.meetings.where((m) => m.clubId != data['id']),
            ...schedules.map(repo.decodeMeeting),
          ];
        }
        if (!mounted || account != ApiSearchRepository(repo.api).account) {
          return;
        }
        await Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ClubDetailPage(
              club: _club(data, page),
              status: status,
              repository: repo,
              data: const ClubMeetingsData(memberships: [], meetings: []),
            ),
          ),
        );
      }
      if (mounted) await _controller.refresh();
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e is ApiException ? e.message : '상세 정보를 불러오지 못했어요.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _create() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MeetingCreatePage(
          repository: widget.repository,
          district: widget.repository.api.config.regionLabel,
        ),
      ),
    );
    if (mounted) await _controller.refresh();
  }

  String get _errorMessage => switch (_controller.error?.code) {
    'AMBIGUOUS_REGION' => '지역명이 여러 곳과 일치해요. ‘부산 중구’처럼 구체적으로 입력해 주세요.',
    'SEARCH_REGION_REQUIRED' => '검색창에 찾을 시·군·구를 입력해 주세요.',
    _ => _controller.error?.message ?? '',
  };
  @override
  Widget build(BuildContext context) {
    final state = _controller, groups = state.kind == SearchKind.groups;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: RefreshIndicator(
              onRefresh: state.refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => Navigator.maybePop(context),
                      child: const Text('‹  이전 화면으로 돌아가기'),
                    ),
                  ),
                  Text(
                    groups ? '동호회 검색' : '모임 탐색',
                    style: SiniearTypography.formTitle,
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      for (final kind in SearchKind.values)
                        SiniearChoiceButton(
                          label: kind == SearchKind.groups ? '동호회' : '번개모임',
                          selected: state.kind == kind,
                          formTypography: true,
                          onPressed: () {
                            if (kind != state.kind) state.change(kind: kind);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (groups) ...[
                    SiniearButton(
                      label: '가입 동호회 모임 보기',
                      formTypography: true,
                      variant: SiniearButtonVariant.secondary,
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => ApiExplorePage(
                            repository: widget.repository,
                            tab: ExploreTab.clubs,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  SiniearFilterRow(
                    children: [
                      for (final interest in MeetingInterest.values)
                        SiniearChoiceButton(
                          label: interest.label,
                          selected:
                              state.category ==
                              (interest == MeetingInterest.all
                                  ? null
                                  : interest.name),
                          textStyle: SiniearTypography.formMedium,
                          onPressed: () => state.change(
                            category: interest == MeetingInterest.all
                                ? null
                                : interest.name,
                            changeCategory: true,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _text,
                    maxLength: 100,
                    textInputAction: TextInputAction.search,
                    style: SiniearTypography.formRegular,
                    onChanged: (value) =>
                        state.change(keyword: value, debounce: true),
                    onSubmitted: (value) => state.change(keyword: value),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: groups ? '동호회 이름이나 관심사 검색' : '모임 이름이나 지역 검색',
                      suffixIcon: IconButton(
                        tooltip: '검색어 지우기',
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _text.clear();
                          state.change(keyword: '');
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (state.page != null) ...[
                    if (state.page!.regions.isNotEmpty)
                      Text(
                        '${state.page!.regions.first['name']} 주변',
                        style: SiniearTypography.formRegular,
                      ),
                    const SizedBox(height: 8),
                    Text(
                      '검색 결과 ${state.page!.totalCount}개',
                      style: SiniearTypography.formMedium,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (state.error != null) ...[
                    Text(_errorMessage, style: SiniearTypography.formRegular),
                    TextButton(
                      onPressed: state.loading
                          ? null
                          : state.items.isEmpty
                          ? state.refresh
                          : state.more,
                      child: const Text('다시 시도'),
                    ),
                    if (state.items.isNotEmpty)
                      TextButton(
                        onPressed: state.refresh,
                        child: const Text('첫 페이지 새로고침'),
                      ),
                  ],
                  if (!state.loading &&
                      state.error == null &&
                      state.items.isEmpty)
                    const Text(
                      '검색 조건에 맞는 모임이 없어요.',
                      style: SiniearTypography.formRegular,
                    ),
                  for (final row in state.items) ...[
                    if (groups)
                      SiniearMeetingCard.club(
                        key: ValueKey(row['id']),
                        category:
                            '${(row['interests'] as List).join(' · ')} · ${_region(row)}',
                        title: row['name'] as String,
                        when: row['description'] as String,
                        where: '회원 ${row['member_count']}명',
                        onTap: () => _open(row),
                      )
                    else
                      SiniearMeetingCard(
                        key: ValueKey(row['id']),
                        category:
                            '${_region(row)} · ${switch (row['category']) {
                              'walk' => '산책',
                              'hobby' => '취미',
                              'exercise' => '운동',
                              _ => '번개모임',
                            }} · ${row['status'] == 'closed' ? '모집 마감' : '모집 중'}',
                        title: row['title'] as String,
                        when: widget.repository.decodeMeeting(row).when,
                        where:
                            '${row['location']} · ${row['participant_count'] ?? 0}명 참여 / ${row['capacity']}명',
                        onTap: () => _open(row),
                      ),
                    const SizedBox(height: 16),
                  ],
                  if (state.loading)
                    const Center(child: CircularProgressIndicator())
                  else if (state.cursor != null)
                    SiniearButton(
                      label: '더 보기',
                      formTypography: true,
                      variant: SiniearButtonVariant.secondary,
                      onPressed: state.more,
                    ),
                  if (groups) ...[
                    const SizedBox(height: 24),
                    SiniearButton(
                      label: '동호회 만들기',
                      formTypography: true,
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ClubManagementPage(
                              repository: ApiClubManagementRepository(
                                widget.repository,
                              ),
                              meetingRepository: widget.repository,
                              initialStage: ClubManagementStage.create,
                            ),
                          ),
                        );
                        if (mounted) await _controller.refresh();
                      },
                    ),
                  ] else ...[
                    const SizedBox(height: 24),
                    SiniearButton(
                      label: '＋ 번개모임 만들기',
                      formTypography: true,
                      onPressed: _create,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: MeetingNavigation(repository: widget.repository),
    );
  }
}
