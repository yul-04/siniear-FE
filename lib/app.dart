import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'features/auth/activity_region.dart';
import 'features/profile/manual_profile_page.dart';
import 'features/profile/profile_repository.dart';
import 'features/profile/profile_page.dart';
import 'features/profile/personal_card_page.dart';
import 'features/profile/personal_card_repository.dart';
import 'features/profile/group_card_page.dart';
import 'features/profile/group_card_repository.dart';
import 'features/profile/new_title_dialog.dart';
import 'features/profile/title_award_controller.dart';
import 'features/profile/title_award_listener.dart';
import 'features/profile/interview_repository.dart';
import 'features/profile/interview_page.dart';
import 'features/profile/group_recommendations.dart';
import 'features/card_book/card_book_repository.dart';
import 'features/card_book/card_book_page.dart';
import 'features/card_book/card_qr_page.dart';
import 'features/card_book/card_scan_page.dart';
import 'features/card_book/card_exchange_repository.dart';
import 'features/card_book/card_exchange_page.dart';
import 'api/api_config.dart';
import 'api/api_client.dart';
import 'api/api_meeting_repository.dart';
import 'api/api_pages.dart';

import 'design_system/design_system.dart';
import 'features/home/first_visit_home_page.dart';
import 'features/home/member_home_page.dart';
import 'features/explore/explore_page.dart';
import 'features/explore/club_meetings_data.dart';
import 'features/meetings/meeting_repository.dart';
import 'features/meetings/meeting_create_page.dart';
import 'features/explore/club_account_scope.dart';
import 'features/explore/club_selection_page.dart';
import 'features/meetings/my_meetings_page.dart';

class SiniearApp extends StatefulWidget {
  const SiniearApp({
    super.key,
    this.clubData = ClubMeetingsData.sample,
    this.meetingRepository,
    this.apiConfig,
    this.apiClient,
    this.showFirstVisitHome = false,
    this.nickname,
    this.initialRegion,
    this.onProfileSaved,
    this.profileRepository,
    this.cardRepository,
    this.groupCardRepository,
    this.titleAwardController,
    this.interviewController,
    this.cardBookRepository,
    this.cardExchangeRepository,
    this.initialRoute = '/',
    this.homeOverride,
    this.routeOverrides = const {},
  });
  final ApiConfig? apiConfig;
  final ApiClient? apiClient;
  final bool showFirstVisitHome;
  final String? nickname;
  final String? initialRegion;
  final ValueChanged<ProfileData>? onProfileSaved;
  final ProfileRepository? profileRepository;
  final PersonalCardRepository? cardRepository;
  final GroupCardRepository? groupCardRepository;
  final TitleAwardController? titleAwardController;
  final InterviewController? interviewController;
  final CardBookRepository? cardBookRepository;
  final CardExchangeRepository? cardExchangeRepository;
  final String initialRoute;
  final Widget? homeOverride;
  final Map<String, WidgetBuilder> routeOverrides;
  final ClubMeetingsData clubData;
  final MeetingRepository? meetingRepository;

  @override
  State<SiniearApp> createState() => _SiniearAppState();
}

class _SiniearAppState extends State<SiniearApp> {
  final _navigator = GlobalKey<NavigatorState>();
  final _titleNavigation = TitleAwardNavigationObserver();
  late final _titleAwards =
      widget.titleAwardController ??
      (_api == null
          ? null
          : TitleAwardController(
              ApiTitleAwardSource(_api!.api, _groupCards),
              SecureTitleAwardStore(
                ApiTitleAwardSource(_api!.api, _groupCards).account,
              ),
            ));
  String? _profileNickname, _profileRegion;
  bool _profileCompleted = false;
  late final _profiles =
      widget.profileRepository ??
      (_api == null ? _localProfile : ApiProfileRepository(_api!.api));
  late final _cards =
      widget.cardRepository ??
      (_api == null
          ? LocalPersonalCardRepository(_profiles)
          : ApiPersonalCardRepository(_api!.api));
  late final _groupCards =
      widget.groupCardRepository ??
      (_api == null
          ? LocalGroupCardRepository()
          : ApiGroupCardRepository(_api!.api));
  late final _cardBook =
      widget.cardBookRepository ??
      (_api == null
          ? LocalCardBookRepository()
          : ApiCardBookRepository(_api!.api));
  late final _exchanges =
      widget.cardExchangeRepository ??
      (_api == null
          ? LocalCardExchangeRepository(
              book: _cardBook is LocalCardBookRepository
                  ? _cardBook
                  : LocalCardBookRepository(),
              cards: const [],
            )
          : ApiCardExchangeRepository(_api!.api, _cards));
  late final _interview =
      widget.interviewController ??
      InterviewController(
        _api == null
            ? LocalInterviewRepository(_profiles, _cards)
            : ApiInterviewRepository(_api!.api),
        _api == null ? MemoryInterviewStore() : SecureInterviewStore(_api!.api),
      );
  late final GroupRecommendationsRepository? _groupRecommendations =
      _api == null ? null : ApiGroupRecommendationsRepository(_api!);
  Future<void> _openInterview(
    BuildContext context, {
    bool firstVisit = false,
  }) async {
    final saved = await Navigator.push<ProfileData>(
      context,
      MaterialPageRoute<ProfileData>(
        settings: const RouteSettings(name: '/profile/interview'),
        builder: (_) => InterviewPage(
          controller: _interview,
          recommendations: _groupRecommendations,
          onProfileSaved: _applyProfile,
          profiles: _profiles,
          cards: _cards,
          firstVisit: firstVisit,
        ),
      ),
    );
    if (saved != null && mounted) _applyProfile(saved);
  }

  late final _localProfile = LocalProfileRepository(
    initial: ProfileData({
      ...ProfileData.sample.values,
      'name': widget.nickname ?? '홍길동',
      'nickname': widget.nickname ?? '홍길동',
      'region_code': ActivityRegions.seoul
          .firstWhere(
            (r) => r.label == widget.initialRegion,
            orElse: () => ActivityRegions.dongjak,
          )
          .code,
    }),
  );
  Future<void> _openManualProfile(BuildContext context) async {
    final repository = _profiles;
    final saved = await Navigator.push<ProfileData>(
      context,
      MaterialPageRoute<ProfileData>(
        settings: const RouteSettings(name: '/profile/create'),
        builder: (_) => ManualProfilePage(
          repository: repository,
          regionLabel: _api?.api.config.regionLabel ?? widget.initialRegion,
        ),
      ),
    );
    if (saved == null || !mounted) return;
    _applyProfile(saved);
  }

  void _applyProfile(ProfileData saved) {
    widget.onProfileSaved?.call(saved);
    setState(() {
      _profileCompleted = true;
      _profileNickname = saved.nickname;
      _profileRegion =
          ActivityRegions.forCode(saved.regionCode)?.label ??
          widget.initialRegion ??
          _api?.api.config.regionLabel ??
          '지역 ${saved.regionCode}';
    });
  }

  Future<void> _openProfile(BuildContext context) => Navigator.push<void>(
    context,
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/profile'),
      builder: (_) => ProfilePage(
        repository: _profiles,
        cards: _cards,
        groups: _groupCards,
        interview: _interview,
        onSaved: _applyProfile,
        regionLabel: _api?.api.config.regionLabel ?? widget.initialRegion,
      ),
    ),
  );

  Future<void> _openCard(BuildContext context) => Navigator.push<void>(
    context,
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/personal-card'),
      builder: (_) => PersonalCardPage(
        profiles: _profiles,
        cards: _cards,
        onProfileSaved: _applyProfile,
        regionLabel: _api?.api.config.regionLabel ?? widget.initialRegion,
      ),
    ),
  );

  @override
  void dispose() {
    if (widget.titleAwardController == null) _titleAwards?.dispose();
    if (widget.interviewController == null) _interview.dispose();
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
          : ApiMeetingRepository(
              widget.apiClient ?? ApiClient(widget.apiConfig!),
            ));
  ApiMeetingRepository? get _api =>
      _meetings is ApiMeetingRepository ? _meetings : null;

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: _navigator,
    navigatorObservers: [_titleNavigation],
    title: '신이어',
    debugShowCheckedModeBanner: false,
    locale: const Locale('ko', 'KR'),
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('ko', 'KR')],
    theme: SiniearTheme.light,
    initialRoute: widget.initialRoute,
    builder: (context, child) {
      Widget scoped() => MeetingRepositoryScope(
        repository: _meetings,
        child: ClubAccountScope(
          data: _api?.joinedClubs ?? widget.clubData,
          child: child!,
        ),
      );
      final content = _api == null
          ? scoped()
          : ListenableBuilder(
              listenable: _api!,
              builder: (context, _) => scoped(),
            );
      return _titleAwards == null
          ? content
          : TitleAwardListener(
              controller: _titleAwards,
              navigatorKey: _navigator,
              observer: _titleNavigation,
              child: content,
            );
    },
    home:
        widget.homeOverride ??
        (widget.showFirstVisitHome && !_profileCompleted
            ? Builder(
                builder: (context) => FirstVisitHomePage(
                  nickname: _profileNickname ?? widget.nickname ?? '회원',
                  region:
                      _profileRegion ??
                      _api?.api.config.regionLabel ??
                      widget.initialRegion ??
                      '서울 동작구',
                  onCards: () => Navigator.pushNamed(context, '/card-book'),
                  onAiProfile: () => _openInterview(context, firstVisit: true),
                  onManualProfile: () => _openManualProfile(context),
                  onProfile: () => _openProfile(context),
                ),
              )
            : Builder(
                builder: (context) => MemberHomePage(
                  profiles: _profiles,
                  cards: _cards,
                  meetings: _meetings,
                  nickname: _profileNickname ?? widget.nickname ?? '회원',
                  refreshMeetings: _api?.refresh,
                  onProfile: () => _openProfile(context),
                  onCard: () => _openCard(context),
                ),
              )),
    routes: {
      '/card-scan': (context) => CardScanPage(
        onScanned: (token) => Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: '/card-confirm'),
            builder: (_) => CardExchangePage(
              token: token,
              myCardId:
                  (ModalRoute.of(context)?.settings.arguments
                          as CardScanArguments?)
                      ?.myCardId,
              repository: _exchanges,
              book: _cardBook,
            ),
          ),
        ),
      ),
      '/card-exchange': (context) => CardQrPage(
        personalCards: _cards,
        groupCards: _groupCards,
        exchanges: _exchanges,
        initialCardId: ModalRoute.of(context)?.settings.arguments as String?,
      ),
      '/card-book': (_) => CardBookPage(repository: _cardBook),
      '/interview-start': (_) => InterviewPage(
        controller: _interview,
        recommendations: _groupRecommendations,
        onProfileSaved: _applyProfile,
        profiles: _profiles,
        cards: _cards,
        firstVisit: true,
      ),
      '/profile/interview': (_) => InterviewPage(
        controller: _interview,
        recommendations: _groupRecommendations,
        onProfileSaved: _applyProfile,
        profiles: _profiles,
        cards: _cards,
      ),
      '/profile': (_) => ProfilePage(
        repository: _profiles,
        cards: _cards,
        groups: _groupCards,
        interview: _interview,
        onSaved: _applyProfile,
        regionLabel: _api?.api.config.regionLabel ?? widget.initialRegion,
      ),
      '/personal-card': (_) => PersonalCardPage(
        profiles: _profiles,
        cards: _cards,
        onProfileSaved: _applyProfile,
        regionLabel: _api?.api.config.regionLabel ?? widget.initialRegion,
      ),
      '/group-card': (context) => GroupCardPage(
        repository: _groupCards,
        newTitleNotice:
            ModalRoute.of(context)?.settings.arguments as NewTitleNotice?,
        onPersonalCard: () => _openCard(context),
      ),
      '/profile/create': (_) => ManualProfilePage(
        repository: _profiles,
        regionLabel: _api?.api.config.regionLabel ?? widget.initialRegion,
      ),
      '/explore': (_) => _api == null
          ? ExplorePage(clubData: widget.clubData)
          : ApiExplorePage(repository: _api!),
      '/clubs': (_) => _api == null
          ? ExplorePage(initialTab: ExploreTab.clubs, clubData: widget.clubData)
          : ApiExplorePage(repository: _api!, tab: ExploreTab.clubs),
      '/my-meetings': (_) => _api == null
          ? MyMeetingsPage(repository: _meetings)
          : ApiMyMeetingsPage(repository: _api!),
      '/meetings/create': (_) =>
          MeetingCreatePage(district: _api?.api.config.regionLabel ?? '동작구'),
      '/clubs/select': (_) => const ClubSelectionPage(),
      '/clubs/create': (context) {
        final id = ModalRoute.of(context)?.settings.arguments;
        return MeetingCreatePage(clubId: id is String ? id : '');
      },
      ...widget.routeOverrides,
    },
  );
}
