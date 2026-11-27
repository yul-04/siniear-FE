import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../design_system/design_system.dart';
import 'explore_data.dart';
import 'club_meetings_data.dart';
import 'club_account_scope.dart';
import 'club_selection_page.dart';
import 'club_meetings_content.dart';
import 'club_directory_page.dart';
import '../meetings/meeting_navigation.dart';
import '../meetings/my_meetings_page.dart';
import '../meetings/meeting_detail_page.dart';
import '../meetings/meeting_adapters.dart';
import '../meetings/meeting_create_page.dart';
import '../meetings/meeting_repository.dart';
import '../meetings/meeting_data.dart';
import '../../api/api_meeting_repository.dart';
import '../../api/api_pages.dart';

enum ExploreTab { lightning, clubs }

class ExplorePage extends StatefulWidget {
  const ExplorePage({
    super.key,
    this.data = ExploreData.sample,
    this.clubData = ClubMeetingsData.sample,
    this.initialTab = ExploreTab.lightning,
    this.onRefresh,
  });
  final ExploreData data;
  final ClubMeetingsData clubData;
  final ExploreTab initialTab;
  final Future<void> Function()? onRefresh;

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  final _searchController = TextEditingController();
  MeetingInterest _interest = MeetingInterest.all;
  late String _district = widget.data.initialDistrict;
  late ExploreTab _tab = widget.initialTab;
  String? _selectedClubId;
  MeetingRepository? _repository;
  int _listVersion = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _repository ??=
        MeetingRepositoryScope.maybeOf(context) ??
        InMemoryMeetingRepository(memberships: () => _clubData.memberships);
  }

  Future<void> _createMeeting() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final result = await Navigator.of(context).push<MeetingDetail>(
      MaterialPageRoute(
        settings: const RouteSettings(name: '/meetings/create'),
        builder: (_) =>
            MeetingCreatePage(repository: _repository, district: _district),
      ),
    );
    if (mounted && result != null) {
      setState(() {
        _searchController.clear();
        _interest = MeetingInterest.all;
        _district = result.district ?? _district;
        _tab = ExploreTab.lightning;
        _listVersion++;
      });
      await widget.onRefresh?.call();
    }
  }

  void _selectTab(ExploreTab tab) {
    if (tab == _tab) return;
    if (tab == ExploreTab.lightning && _repository is ApiMeetingRepository) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              ApiExplorePage(repository: _repository! as ApiMeetingRepository),
        ),
      );
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() => _tab = tab);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showUpcoming(String title) {
    FocusManager.instance.primaryFocus?.unfocus();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$title 화면을 준비하고 있어요.')));
  }

  ClubMeetingsData get _clubData =>
      ClubAccountScope.maybeOf(context) ?? widget.clubData;

  Future<void> _createClubMeeting(ClubMembership club) async {
    final result = await Navigator.push<MeetingDetail>(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/clubs/select'),
        builder: (_) => ClubSelectionPage(
          data: _clubData,
          repository: _repository,
          initialClubId: club.id,
          district: _district,
        ),
      ),
    );
    if (mounted && result != null) {
      setState(() {
        _selectedClubId = result.clubId;
        _tab = ExploreTab.clubs;
        _listVersion++;
      });
      await widget.onRefresh?.call();
    }
  }

  void _myMeetings() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => _repository is ApiMeetingRepository
          ? ApiMyMeetingsPage(repository: _repository! as ApiMeetingRepository)
          : MyMeetingsPage(repository: _repository!),
    ),
  );
  void _searchClubs() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) =>
          ClubDirectoryPage(data: _clubData, repository: _repository),
    ),
  );

  void _reset() => setState(() {
    _searchController.clear();
    _interest = MeetingInterest.all;
    _district = widget.data.initialDistrict;
  });

  Future<void> _chooseDistrict() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final selected = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: SiniearColors.background,
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('모임을 찾을 지역', style: SiniearTypography.medium),
              const SizedBox(height: 16),
              for (final district in widget.data.districts) ...[
                SiniearChoiceButton(
                  label: district,
                  selected: district == _district,
                  onPressed: () => Navigator.pop(context, district),
                ),
                const SizedBox(height: 8),
              ],
              SiniearButton(
                label: '닫기',
                variant: SiniearButtonVariant.secondary,
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && selected != null) setState(() => _district = selected);
  }

  Future<void> _showMeeting(ExploreMeeting meeting) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await MeetingDetailPage.open(
      context,
      detailFromExplore(meeting),
      repository: _repository,
    );
    if (mounted) setState(() {});
    await widget.onRefresh?.call();
  }

  @override
  Widget build(BuildContext context) {
    final sectionGap = _tab == ExploreTab.clubs && _clubData.canCreateMeeting
        ? 16.0
        : 24.0;
    final created = _repository!.createdMeetings
        .where((_) => !_repository!.isRemote)
        .where((snapshot) => snapshot.meeting.clubId == null)
        .map(
          (snapshot) => ExploreMeeting(
            id: snapshot.meeting.id,
            interest: MeetingInterest.values.firstWhere(
              (interest) => interest.label == snapshot.meeting.interest,
              orElse: () => MeetingInterest.hobby,
            ),
            title: snapshot.meeting.title,
            when: snapshot.meeting.when,
            location: snapshot.meeting.location,
            participants: snapshot.participants,
            capacity: snapshot.meeting.capacity,
            district: snapshot.meeting.district ?? widget.data.initialDistrict,
          ),
        )
        .toList();
    final createdIds = created.map((meeting) => meeting.id).toSet();
    final results =
        [
              ...created,
              ...widget.data.meetings.where(
                (meeting) => !createdIds.contains(meeting.id),
              ),
            ]
            .where(
              (meeting) =>
                  meeting.matches(_searchController.text, _interest, _district),
            )
            .toList();
    final unfiltered =
        _searchController.text.trim().isEmpty &&
        _interest == MeetingInterest.all &&
        _district == widget.data.initialDistrict;
    final count = unfiltered
        ? (widget.data.reportedTotal == null
              ? results.length
              : widget.data.reportedTotal! +
                    created
                        .where((meeting) => meeting.district == _district)
                        .length)
        : results.length;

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
                physics: widget.onRefresh == null
                    ? null
                    : const AlwaysScrollableScrollPhysics(),
                key: PageStorageKey('explore-${_tab.name}-list-$_listVersion'),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                children: [
                  if (_tab == ExploreTab.clubs)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _repository!.isRemote
                              ? '서버에 등록된 동호회 일정'
                              : '가입한 동호회 회원들과 함께',
                          style: SiniearTypography.formRegular,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                '모임 탐색',
                                style: SiniearTypography.formTitle,
                              ),
                            ),
                            OutlinedButton(
                              onPressed: _myMeetings,
                              style: OutlinedButton.styleFrom(
                                textStyle: SiniearTypography.formRegular,
                                minimumSize: const Size(112, 40),
                                shape: const RoundedRectangleBorder(
                                  borderRadius: SiniearRadii.field,
                                ),
                              ),
                              child: const Text('내 모임'),
                            ),
                          ],
                        ),
                      ],
                    )
                  else
                    SiniearPageHeader(
                      contextLabel: '우리 동네에서 함께해요',
                      title: '모임 탐색',
                      onSettings: () => _showUpcoming('설정'),
                      titleAction: OutlinedButton(
                        onPressed: _myMeetings,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(112, 40),
                          textStyle: SiniearTypography.formRegular,
                          shape: const RoundedRectangleBorder(
                            borderRadius: SiniearRadii.field,
                          ),
                        ),
                        child: const Text('내 모임'),
                      ),
                    ),
                  SizedBox(height: sectionGap),
                  _MeetingTabs(selected: _tab, onSelected: _selectTab),
                  SizedBox(height: sectionGap),
                  if (_tab == ExploreTab.clubs &&
                      _repository is ApiMeetingRepository)
                    ApiClubContent(
                      repository: _repository! as ApiMeetingRepository,
                      selectedId: _selectedClubId,
                      onSelect: (id) => setState(() => _selectedClubId = id),
                      onCreate: _createClubMeeting,
                      onRefresh: widget.onRefresh,
                      onSearch: _searchClubs,
                    )
                  else if (_tab == ExploreTab.clubs)
                    ClubMeetingsContent(
                      repository: _repository,
                      data: ClubMeetingsData(
                        memberships: _clubData.memberships,
                        meetings: [
                          for (final snapshot in _repository!.createdMeetings)
                            if (snapshot.meeting.clubId != null)
                              ClubMeeting(
                                id: snapshot.meeting.id,
                                clubId: snapshot.meeting.clubId!,
                                title: snapshot.meeting.title,
                                when: snapshot.meeting.when,
                                location: snapshot.meeting.location,
                                participants: snapshot.participants,
                              ),
                          ..._clubData.meetings,
                        ],
                      ),
                      selectedClubId: _selectedClubId,
                      onClubSelected: (id) =>
                          setState(() => _selectedClubId = id),
                      onSearch: _searchClubs,
                      onCreateMeeting: _createClubMeeting,
                    )
                  else ...[
                    SiniearFilterRow(
                      key: const PageStorageKey('interest-filters'),
                      children: [
                        for (final interest in MeetingInterest.values)
                          SiniearChoiceButton(
                            label: interest.label,
                            selected: interest == _interest,
                            textStyle: SiniearTypography.medium,
                            onPressed: () {
                              if (_repository!.isRemote) {
                                _showUpcoming('관심사 필터');
                              } else {
                                setState(() => _interest = interest);
                              }
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    _SearchField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      onClear: () => setState(_searchController.clear),
                    ),
                    const SizedBox(height: 24),
                    _ResultsHeading(
                      count: count,
                      district: _district,
                      onDistrict: _chooseDistrict,
                    ),
                    const SizedBox(height: 16),
                    if (results.isEmpty)
                      _EmptyResults(onReset: _reset)
                    else
                      for (var index = 0; index < results.length; index++) ...[
                        if (index > 0) const SizedBox(height: 16),
                        SiniearMeetingCard(
                          key: ValueKey(results[index].id),
                          category: results[index].category,
                          title: results[index].title,
                          when: results[index].when,
                          where:
                              '${results[index].location} · ${_repository!.read(detailFromExplore(results[index])).participants}명 참여 / ${results[index].capacity}명',
                          onTap: () => _showMeeting(results[index]),
                        ),
                      ],
                    const SizedBox(height: 40),
                    SiniearButton(
                      label: '＋ 번개모임 만들기',
                      formTypography: true,
                      onPressed: _createMeeting,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: MeetingNavigation(
              repository: _repository!,
              onMeetings: _myMeetings,
            ),
          ),
        ),
      ),
    );
  }
}

class _MeetingTabs extends StatelessWidget {
  const _MeetingTabs({required this.selected, required this.onSelected});
  final ExploreTab selected;
  final ValueChanged<ExploreTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final lightning = SiniearChoiceButton(
      label: '번개모임',
      selected: selected == ExploreTab.lightning,
      formTypography: true,
      onPressed: () => onSelected(ExploreTab.lightning),
    );
    final clubs = SiniearChoiceButton(
      label: '동호회',
      selected: selected == ExploreTab.clubs,
      formTypography: true,
      onPressed: () => onSelected(ExploreTab.clubs),
    );
    if (MediaQuery.textScalerOf(context).scale(24) > 32) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [lightning, const SizedBox(height: 16), clubs],
      );
    }
    return Row(
      children: [
        Expanded(child: lightning),
        const SizedBox(width: 16),
        Expanded(child: clubs),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    style: SiniearTypography.regular,
    textInputAction: TextInputAction.search,
    onSubmitted: (_) => FocusScope.of(context).unfocus(),
    decoration: InputDecoration(
      hintText: '어떤 모임을 찾으세요?',
      hintStyle: SiniearTypography.regular.copyWith(
        color: SiniearColors.navInactive,
      ),
      filled: true,
      fillColor: SiniearColors.soft,
      contentPadding: const EdgeInsets.fromLTRB(0, 16, 16, 16),
      constraints: const BoxConstraints(minHeight: 56),
      prefixIconConstraints: const BoxConstraints(minWidth: 56, minHeight: 56),
      prefixIcon: SizedBox(
        width: 56,
        height: 56,
        child: Center(
          child: SvgPicture.asset(
            'assets/icons/explore_search.svg',
            width: 24,
            height: 24,
            excludeFromSemantics: true,
          ),
        ),
      ),
      suffixIcon: controller.text.isEmpty
          ? null
          : IconButton(
              tooltip: '검색어 지우기',
              onPressed: onClear,
              icon: const Icon(Icons.close),
            ),
      border: const OutlineInputBorder(
        borderRadius: SiniearRadii.control,
        borderSide: BorderSide.none,
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: SiniearRadii.control,
        borderSide: BorderSide.none,
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: SiniearRadii.control,
        borderSide: BorderSide(color: SiniearColors.primary, width: 2),
      ),
    ),
  );
}

class _ResultsHeading extends StatelessWidget {
  const _ResultsHeading({
    required this.count,
    required this.district,
    required this.onDistrict,
  });
  final int count;
  final String district;
  final VoidCallback onDistrict;

  @override
  Widget build(BuildContext context) {
    final regionWidth =
        MediaQuery.textScalerOf(context).scale(16) * district.length + 16;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: EdgeInsets.only(right: regionWidth + 8),
          child: Semantics(
            liveRegion: true,
            child: Text('가까운 모임 $count개', style: SiniearTypography.medium),
          ),
        ),
        Positioned(
          right: 0,
          top: -8,
          bottom: -8,
          width: regionWidth,
          child: Tooltip(
            message: '지역 선택',
            child: TextButton(
              onPressed: onDistrict,
              style: TextButton.styleFrom(
                foregroundColor: SiniearColors.text,
                textStyle: SiniearTypography.regular,
                minimumSize: const Size(48, 48),
                padding: EdgeInsets.zero,
                alignment: Alignment.centerRight,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(district),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_drop_down, size: 12),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyResults extends StatelessWidget {
  const _EmptyResults({required this.onReset});
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: const BoxDecoration(
      color: SiniearColors.soft,
      borderRadius: SiniearRadii.control,
    ),
    child: Column(
      children: [
        const Text(
          '조건에 맞는 모임이 없어요.',
          style: SiniearTypography.medium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        const Text('다른 검색어나 관심사, 지역으로 찾아보세요.', textAlign: TextAlign.center),
        const SizedBox(height: 16),
        SiniearButton(
          label: '검색 조건 초기화',
          variant: SiniearButtonVariant.secondary,
          onPressed: onReset,
        ),
      ],
    ),
  );
}
