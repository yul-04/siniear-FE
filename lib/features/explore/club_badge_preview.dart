import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import '../../design_system/design_system.dart';
import 'club_badge_page.dart';
import 'club_badge_repository.dart';
import 'club_detail_page.dart';
import 'club_meetings_data.dart';

ClubBadgePage localBadgePreview(String stage) => ClubBadgePage(
  repository: LocalClubBadgeRepository(registered: stage == 'M23-2'),
  initialSelection: stage == 'M23-1' ? BadgeImage.preview() : null,
);

class ClubBadgePreviewApp extends StatelessWidget {
  ClubBadgePreviewApp({super.key, required this.stage})
    : repository = LocalClubBadgeRepository(registered: stage == 'M23-2');
  final String stage;
  final LocalClubBadgeRepository repository;
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: SiniearTheme.light,
    locale: const Locale('ko', 'KR'),
    supportedLocales: const [Locale('ko', 'KR')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    initialRoute: '/badge',
    home: ClubDetailPage(
      club: ClubMeetingsData.leaderSample.memberships.first,
      status: ClubDetailStatus.leader,
      data: ClubMeetingsData.leaderSample,
      badgeRepository: repository,
    ),
    routes: {
      '/badge': (_) => ClubBadgePage(
        repository: repository,
        initialSelection: stage == 'M23-1' ? BadgeImage.preview() : null,
      ),
    },
  );
}
