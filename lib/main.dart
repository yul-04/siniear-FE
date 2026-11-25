import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'api/api_config.dart';
import 'api/api_client.dart';
import 'api/api_meeting_repository.dart';
import 'api/api_pages.dart';

import 'design_system/design_system.dart';
import 'design_system/preview_page.dart';
import 'design_system/redesign/preview_page.dart';
import 'features/home/home_page.dart';
import 'features/explore/explore_page.dart';
import 'features/explore/club_meetings_data.dart';
import 'features/calls/calls_page.dart';
import 'features/calls/calls_controller.dart';
import 'features/meetings/meeting_repository.dart';
import 'features/meetings/meeting_detail_page.dart';
import 'features/meetings/meeting_create_page.dart';
import 'features/explore/club_account_scope.dart';
import 'features/explore/club_selection_page.dart';
import 'features/meetings/meeting_redesign_preview.dart';
import 'features/meetings/my_meetings_page.dart';

void main() => runApp(
  SiniearApp(
    apiConfig: const bool.fromEnvironment('USE_API', defaultValue: true)
        ? ApiConfig.fromEnvironment()
        : null,
    clubData: const bool.fromEnvironment('DEMO_CLUB_LEADER')
        ? ClubMeetingsData.leaderSample
        : ClubMeetingsData.sample,
  ),
);

class SiniearApp extends StatefulWidget {
  const SiniearApp({
    super.key,
    this.clubData = ClubMeetingsData.sample,
    this.meetingRepository,
    this.apiConfig,
  });
  final ApiConfig? apiConfig;
  final ClubMeetingsData clubData;
  final MeetingRepository? meetingRepository;

  @override
  State<SiniearApp> createState() => _SiniearAppState();
}

class _SiniearAppState extends State<SiniearApp> {
  final _calls = CallsController();
  @override
  void dispose() {
    _calls.dispose();
    if (widget.meetingRepository == null && _meetings is ApiMeetingRepository) {
      _meetings.dispose();
    }
    super.dispose();
  }

  late final _meetings =
      widget.meetingRepository ??
      (widget.apiConfig == null
          ? InMemoryMeetingRepository(
              memberships: () => widget.clubData.memberships,
            )
          : ApiMeetingRepository(ApiClient(widget.apiConfig!)));
  ApiMeetingRepository? get _api =>
      _meetings is ApiMeetingRepository ? _meetings : null;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '신이어',
    debugShowCheckedModeBanner: false,
    locale: const Locale('ko', 'KR'),
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('ko', 'KR')],
    theme: SiniearTheme.light,
    builder: (context, child) {
      Widget scoped() => MeetingRepositoryScope(
        repository: _meetings,
        child: ClubAccountScope(
          data: _api?.ownedClubs ?? widget.clubData,
          child: CallsScope(controller: _calls, child: child!),
        ),
      );
      return _api == null
          ? scoped()
          : ListenableBuilder(
              listenable: _api!,
              builder: (context, _) => scoped(),
            );
    },
    home: const bool.fromEnvironment('MEETINGS_PREVIEW')
        ? const MeetingRedesignPreviewPage()
        : const bool.fromEnvironment('REDESIGN_PREVIEW')
        ? const RedesignPreviewPage()
        : _api == null
        ? Builder(
            builder: (context) => HomePage(
              onAppointments: () =>
                  Navigator.pushNamed(context, '/my-meetings'),
            ),
          )
        : ApiHomePage(repository: _api!),
    routes: {
      '/design-system': (_) => const DesignSystemPreviewPage(),
      '/design-system/new': (_) => const RedesignPreviewPage(),
      '/meetings/redesign-preview': (_) => const MeetingRedesignPreviewPage(),
      '/explore': (_) => _api == null
          ? ExplorePage(clubData: widget.clubData)
          : ApiExplorePage(repository: _api!),
      '/clubs': (_) => _api == null
          ? ExplorePage(initialTab: ExploreTab.clubs, clubData: widget.clubData)
          : ApiExplorePage(repository: _api!, tab: ExploreTab.clubs),
      '/calls': (_) => CallsPage(demoBanner: _api != null),
      '/my-meetings': (_) => _api == null
          ? MyMeetingsPage(repository: _meetings)
          : ApiMyMeetingsPage(repository: _api!),
      '/meeting': (_) => const MeetingDetailPage(),
      '/meetings/create': (_) =>
          MeetingCreatePage(district: _api?.api.config.regionLabel ?? '동작구'),
      '/clubs/select': (_) => const ClubSelectionPage(),
      '/clubs/create': (context) {
        final id = ModalRoute.of(context)?.settings.arguments;
        return MeetingCreatePage(clubId: id is String ? id : '');
      },
    },
  );
}
