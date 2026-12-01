import 'package:flutter/material.dart';
import '../design_system/design_system.dart';
import '../features/explore/explore_page.dart';
import '../features/explore/explore_data.dart';
import '../features/explore/club_meetings_data.dart';
import '../features/explore/club_meetings_content.dart';
import '../features/explore/club_account_scope.dart';
import '../features/meetings/meeting_detail_page.dart';
import '../features/meetings/meeting_repository.dart';
import '../features/meetings/my_meetings_page.dart';
import 'api_meeting_repository.dart';
import 'api_search_page.dart';

class ApiDataPage extends StatefulWidget {
  const ApiDataPage({
    super.key,
    required this.repository,
    required this.builder,
  });
  final ApiMeetingRepository repository;
  final Widget Function(BuildContext, Future<void> Function()) builder;
  @override
  State<ApiDataPage> createState() => _ApiDataPageState();
}

class _ApiDataPageState extends State<ApiDataPage> {
  bool _loading = true;
  String? _error;
  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      await widget.repository.refresh();
      if (mounted) {
        setState(() {
          _loading = false;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = error is MeetingRequestException
              ? error.message
              : '목록을 불러오지 못했어요. 다시 시도해 주세요.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('신이어')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: _loading
                ? const CircularProgressIndicator()
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, style: SiniearTypography.regular),
                      const SizedBox(height: 16),
                      SiniearButton(
                        label: '다시 불러오기',
                        onPressed: () {
                          setState(() => _loading = true);
                          _refresh();
                        },
                      ),
                    ],
                  ),
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListenableBuilder(
        listenable: widget.repository,
        builder: (context, _) => widget.builder(context, _refresh),
      ),
    );
  }
}

class ApiExplorePage extends StatelessWidget {
  const ApiExplorePage({
    super.key,
    required this.repository,
    this.tab = ExploreTab.lightning,
  });
  final ApiMeetingRepository repository;
  final ExploreTab tab;
  @override
  Widget build(BuildContext context) => tab == ExploreTab.lightning
      ? ApiSearchPage(repository: repository)
      : ApiDataPage(
          repository: repository,
          builder: (context, refresh) {
            final independent = repository.meetings.where(
              (meeting) => meeting.clubId == null,
            );
            final districts = {
              repository.api.config.regionLabel,
              ...independent.map((meeting) => meeting.district!),
            };
            return MeetingRepositoryScope(
              repository: repository,
              child: ClubAccountScope(
                data: repository.joinedClubs,
                child: ExplorePage(
                  initialTab: tab,
                  onRefresh: refresh,
                  clubData: repository.joinedClubs,
                  data: ExploreData(
                    initialDistrict: repository.api.config.regionLabel,
                    districts: districts.toList(),
                    meetings: [
                      for (final meeting in independent)
                        ExploreMeeting(
                          id: meeting.id,
                          interest: MeetingInterest.all,
                          title: meeting.title,
                          when: meeting.when,
                          location: meeting.location,
                          participants: meeting.participants,
                          capacity: meeting.capacity,
                          district: meeting.district!,
                          categoryLabel: meeting.category,
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
}

class ApiMyMeetingsPage extends StatelessWidget {
  const ApiMyMeetingsPage({super.key, required this.repository});
  final ApiMeetingRepository repository;
  @override
  Widget build(BuildContext context) => ApiDataPage(
    repository: repository,
    builder: (context, refresh) => MyMeetingsPage(repository: repository),
  );
}

class ApiClubContent extends StatelessWidget {
  const ApiClubContent({
    super.key,
    required this.repository,
    required this.selectedId,
    required this.onSelect,
    required this.onCreate,
    required this.onSearch,
    this.onRefresh,
  });
  final ApiMeetingRepository repository;
  final String? selectedId;
  final ValueChanged<String?> onSelect;
  final ValueChanged<ClubMembership> onCreate;
  final VoidCallback onSearch;
  final Future<void> Function()? onRefresh;
  @override
  Widget build(BuildContext context) {
    final data = repository.joinedClubs;
    final clubs = data.approvedClubs;
    final ids = clubs.map((c) => c.id).toSet();
    if (clubs.isEmpty) {
      return ClubMeetingsContent(
        data: data,
        repository: repository,
        selectedClubId: null,
        onClubSelected: onSelect,
        onSearch: onSearch,
        onCreateMeeting: onCreate,
      );
    }
    final selection = ids.contains(selectedId) ? selectedId : null;
    final meetings = repository.meetings
        .where(
          (meeting) =>
              ids.contains(meeting.clubId) &&
              (selection == null || meeting.clubId == selection),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SiniearFilterRow(
          key: const PageStorageKey('api-group-filters'),
          children: [
            SiniearChoiceButton(
              label: '전체',
              selected: selection == null,
              onPressed: () => onSelect(null),
              textStyle: SiniearTypography.formMedium,
            ),
            for (final group in clubs)
              SiniearChoiceButton(
                label: group.name,
                selected: selection == group.id,
                onPressed: () => onSelect(group.id),
                textStyle: SiniearTypography.formMedium,
              ),
          ],
        ),
        const SizedBox(height: 24),
        ClubSearchButton(onPressed: onSearch),
        const SizedBox(height: 24),
        Text('동호회 일정 ${meetings.length}개', style: SiniearTypography.formMedium),
        const SizedBox(height: 16),
        if (meetings.isEmpty)
          const Text('등록된 동호회 일정이 없어요.', style: SiniearTypography.formRegular),
        for (final meeting in meetings) ...[
          SiniearMeetingCard(
            category: meeting.category,
            title: meeting.title,
            when: meeting.when,
            where:
                '${meeting.location} · ${meeting.participants}명 참여 / ${meeting.capacity}명',
            onTap: () async {
              await MeetingDetailPage.open(
                context,
                meeting,
                repository: repository,
              );
              await onRefresh?.call();
            },
          ),
          const SizedBox(height: 16),
        ],
        if (clubs.isNotEmpty) ...[
          const SizedBox(height: 24),
          SiniearButton(
            label: '＋ 동호회 모임 만들기',
            formTypography: true,
            onPressed: () => onCreate(
              clubs.firstWhere(
                (club) => club.id == selection,
                orElse: () => clubs.first,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
