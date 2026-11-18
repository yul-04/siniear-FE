import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'design_system/design_system.dart';
import 'design_system/preview_page.dart';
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

void main() => runApp(
  SiniearApp(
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
  });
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
    super.dispose();
  }

  late final _meetings =
      widget.meetingRepository ??
      InMemoryMeetingRepository(memberships: () => widget.clubData.memberships);

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '신이어',
    debugShowCheckedModeBanner: false,
    locale: const Locale('ko', 'KR'),
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('ko', 'KR')],
    theme: SiniearTheme.light,
    builder: (context, child) => MeetingRepositoryScope(
      repository: _meetings,
      child: ClubAccountScope(
        data: widget.clubData,
        child: CallsScope(controller: _calls, child: child!),
      ),
    ),
    home: const HomePage(),
    routes: {
      '/design-system': (_) => const DesignSystemPreviewPage(),
      '/explore': (_) => ExplorePage(clubData: widget.clubData),
      '/clubs': (_) =>
          ExplorePage(initialTab: ExploreTab.clubs, clubData: widget.clubData),
      '/calls': (_) => const CallsPage(),
      '/meeting': (_) => const MeetingDetailPage(),
      '/meetings/create': (_) => const MeetingCreatePage(),
      '/clubs/select': (_) => const ClubSelectionPage(),
      '/clubs/create': (context) {
        final id = ModalRoute.of(context)?.settings.arguments;
        return MeetingCreatePage(clubId: id is String ? id : '');
      },
    },
  );
}
