import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/auth_gate.dart';
import 'features/auth/kakao_login.dart';
import 'features/auth/login_page.dart';
import 'features/auth/onboarding_preview.dart';
import 'features/auth/activity_region.dart';
import 'features/profile/manual_profile_page.dart';
import 'features/profile/profile_repository.dart';
import 'features/profile/profile_page.dart';
import 'features/profile/personal_card_page.dart';
import 'features/profile/personal_card_repository.dart';
import 'features/profile/group_card_page.dart';
import 'features/profile/group_card_repository.dart';
import 'features/profile/new_title_dialog.dart';
import 'features/profile/interview_repository.dart';
import 'features/profile/interview_page.dart';
import 'features/profile/group_recommendations.dart';
import 'features/explore/club_badge_preview.dart';
import 'features/explore/club_management_preview.dart';
import 'features/card_book/card_book_repository.dart';
import 'features/card_book/card_book_page.dart';
import 'features/card_book/received_card_page.dart';
import 'features/card_book/card_qr_page.dart';
import 'features/card_book/card_qr_preview.dart';
import 'features/card_book/card_scan_page.dart';
import 'features/card_book/share_card_selection_page.dart';
import 'features/card_book/card_exchange_repository.dart';
import 'features/card_book/card_exchange_page.dart';
import 'design_system/redesign/redesign.dart';
import 'api/api_config.dart';
import 'api/api_client.dart';
import 'api/api_meeting_repository.dart';
import 'api/api_pages.dart';

import 'design_system/design_system.dart';
import 'design_system/preview_page.dart';
import 'design_system/redesign/preview_page.dart';
import 'features/home/home_page.dart';
import 'features/home/first_visit_home_page.dart';
import 'features/home/member_home_page.dart';
import 'features/meetings/meeting_data.dart';
import 'features/meetings/meeting_draft.dart';
import 'features/explore/explore_page.dart';
import 'features/explore/club_meetings_data.dart';
import 'features/meetings/meeting_repository.dart';
import 'features/meetings/meeting_detail_page.dart';
import 'features/meetings/meeting_create_page.dart';
import 'features/explore/club_account_scope.dart';
import 'features/explore/club_selection_page.dart';
import 'features/meetings/meeting_redesign_preview.dart';
import 'features/meetings/my_meetings_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const clubScreen = String.fromEnvironment('CLUB_SCREEN_PREVIEW');
  if (clubManagementScreens.containsKey(clubScreen)) {
    runApp(ClubManagementPreviewApp(screen: clubScreen));
    return;
  }
  const badgeScreen = String.fromEnvironment('BADGE_SCREEN_PREVIEW');
  if (['M23', 'M23-1', 'M23-2'].contains(badgeScreen)) {
    runApp(ClubBadgePreviewApp(stage: badgeScreen));
    return;
  }
  const profileScreen = String.fromEnvironment('PROFILE_SCREEN_PREVIEW');
  if (profileScreen == 'Q03' || profileScreen == 'Q04') {
    final book = LocalCardBookRepository();
    final exchange = LocalCardExchangeRepository(
      book: book,
      cards: [exchangePreviewCard()],
    );
    final saved = profileScreen == 'Q04'
        ? await exchange.save(exchangePreviewToken)
        : null;
    runApp(
      SiniearApp(
        showMemberHome: true,
        cardBookRepository: book,
        cardExchangeRepository: exchange,
        savedExchangePreview: saved,
      ),
    );
    return;
  }
  if (profileScreen == 'Q01' ||
      profileScreen == 'Q02' ||
      profileScreen == 'Q05') {
    final profiles = LocalProfileRepository(
      initial: ProfileData({
        ...ProfileData.sample.values,
        'nickname': '햇살산책',
        'card_name_mode': 'nickname',
        'job_title': '설비 관리',
      }),
    );
    final cards = LocalPersonalCardRepository(profiles);
    await cards.save(null, const PersonalCardSettings());
    runApp(
      SiniearApp(
        showMemberHome: true,
        profileRepository: profiles,
        cardRepository: cards,
        groupCardRepository: qrPreviewGroups(),
      ),
    );
    return;
  }
  if (profileScreen == 'N01' ||
      profileScreen.startsWith('N03') ||
      profileScreen == 'N05' ||
      profileScreen == 'N04' ||
      profileScreen == 'N08' ||
      profileScreen == 'N10' ||
      profileScreen == 'N11' ||
      profileScreen == 'N12' ||
      profileScreen == 'O01' ||
      profileScreen == '001' ||
      profileScreen == 'N09' ||
      profileScreen == 'N09-A' ||
      profileScreen == 'N06' ||
      profileScreen == 'N06-B' ||
      profileScreen == 'N07') {
    runApp(
      SiniearApp(
        showMemberHome: true,
        groupCardRepository:
            [
              'N04',
              'N08',
              'N10',
              'N11',
              'N12',
              'O01',
              '001',
            ].contains(profileScreen)
            ? LocalGroupCardRepository.preview()
            : null,
        profileRepository: LocalProfileRepository(
          initial: ProfileData({
            ...ProfileData.sample.values,
            'nickname': '햇살산책',
            'card_name_mode': 'nickname',
            'age_band': '60대',
            'job_title': '설비 관리',
            'intro': '30년간 설비를 돌보며 쌓은 경험을\n이웃과 나누고, 목공을 배우고 싶어요',
            'experience': '설비 관리 30년\n기계 점검과 수리',
            'interests': ['목공', '스마트폰 사진'],
            'activity_goals': ['작은 생활용품 만들기', '경험 나누기'],
          }),
        ),
      ),
    );
    return;
  }
  if (const bool.fromEnvironment('HOME_PREVIEW')) {
    final tomorrow = koreaNow().add(const Duration(days: 1));
    final previewStart = DateTime(
      tomorrow.year,
      tomorrow.month,
      tomorrow.day,
      10,
    );
    runApp(
      SiniearApp(
        showMemberHome: true,
        profileRepository: LocalProfileRepository(
          initial: ProfileData({
            ...ProfileData.sample.values,
            'nickname': '햇살산책',
            'card_name_mode': 'nickname',
            'intro': '고치는 손길로\n이웃을 잇는 사람',
            'job_title': '설비 관리',
            'age_band': '60대',
          }),
        ),
        meetingRepository: InMemoryMeetingRepository(
          initial: [
            MeetingSnapshot(
              meeting: MeetingDetail(
                id: 'home-preview-walk',
                title: '아침 공원 산책',
                category: '번개모임',
                when: '${meetingDateLabel(previewStart)} 오전 10시',
                location: '보라매공원 정문 앞',
                participants: 6,
                capacity: 8,
                startAt: previewStart,
              ),
              participants: 6,
              registration: MeetingRegistration.confirmed,
            ),
          ],
        ),
      ),
    );
    return;
  }
  if (const bool.fromEnvironment('PROFILE_PREVIEW')) {
    runApp(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: SiniearTheme.light,
        locale: const Locale('ko', 'KR'),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('ko', 'KR')],
        home: ManualProfilePage(repository: LocalProfileRepository()),
      ),
    );
    return;
  }
  if (const bool.fromEnvironment('FIRST_VISIT_PREVIEW')) {
    runApp(const SiniearApp(showFirstVisitHome: true, nickname: '홍길동'));
    return;
  }
  const onboardingPreview = String.fromEnvironment('ONBOARDING_PREVIEW');
  if (const bool.fromEnvironment('LOGIN_PREVIEW') ||
      onboardingPreview.isNotEmpty) {
    runApp(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: SiniearTheme.light,
        locale: const Locale('ko', 'KR'),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('ko', 'KR')],
        home: onboardingPreview.isEmpty
            ? const LoginPage(onLogin: null)
            : OnboardingPreviewPage(
                startWithRegion:
                    onboardingPreview == '4' || onboardingPreview == 'L04',
                completedBuilder: (name, region) => SiniearApp(
                  showFirstVisitHome: true,
                  nickname: name,
                  initialRegion: region.label,
                ),
              ),
      ),
    );
    return;
  }
  const key = String.fromEnvironment('KAKAO_NATIVE_APP_KEY');
  final useApi = const bool.fromEnvironment('USE_API', defaultValue: true);
  final config = useApi ? ApiConfig.fromEnvironment() : null;
  const preview =
      bool.fromEnvironment('MEETINGS_PREVIEW') ||
      bool.fromEnvironment('REDESIGN_PREVIEW');
  if (useApi && !preview && config!.token.isEmpty) {
    if (key.isNotEmpty && supportsKakaoLogin) {
      KakaoSdk.init(nativeAppKey: key, loggingEnabled: false);
    }
    final auth = AuthController(
      config: config,
      store: SecureSessionStore(config.origin),
      kakaoSignIn: signInWithKakao,
    );
    runApp(
      AuthGate(
        controller: auth,
        loginConfigured: key.isNotEmpty && supportsKakaoLogin,
        signedInBuilder: (client) => SiniearApp(
          key: ValueKey(client.config.userId),
          apiConfig: client.config,
          apiClient: client,
          showFirstVisitHome: auth.createdProfileThisSession,
          showMemberHome: true,
          nickname: auth.nickname,
          onProfileSaved: (profile) => auth.updateProfileDetails(
            seniorId: profile.id,
            nickname: profile.nickname,
            regionCode: profile.regionCode,
          ),
        ),
        previewBuilder: kDebugMode
            ? (_) => const SiniearApp(showMemberHome: true)
            : null,
      ),
    );
    return;
  }
  runApp(
    SiniearApp(
      showMemberHome: !preview,
      apiConfig: preview ? null : config,
      clubData: const bool.fromEnvironment('DEMO_CLUB_LEADER')
          ? ClubMeetingsData.leaderSample
          : ClubMeetingsData.sample,
    ),
  );
}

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
    this.showMemberHome = false,
    this.profileRepository,
    this.cardRepository,
    this.groupCardRepository,
    this.interviewController,
    this.cardBookRepository,
    this.cardExchangeRepository,
    this.savedExchangePreview,
  });
  final ApiConfig? apiConfig;
  final ApiClient? apiClient;
  final bool showFirstVisitHome;
  final String? nickname;
  final String? initialRegion;
  final ValueChanged<ProfileData>? onProfileSaved;
  final bool showMemberHome;
  final ProfileRepository? profileRepository;
  final PersonalCardRepository? cardRepository;
  final GroupCardRepository? groupCardRepository;
  final InterviewController? interviewController;
  final CardBookRepository? cardBookRepository;
  final CardExchangeRepository? cardExchangeRepository;
  final SavedCardExchange? savedExchangePreview;
  final ClubMeetingsData clubData;
  final MeetingRepository? meetingRepository;

  @override
  State<SiniearApp> createState() => _SiniearAppState();
}

class _SiniearAppState extends State<SiniearApp> {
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
          ? (['N06', 'N06-B', 'N07'].contains(
                  const String.fromEnvironment('PROFILE_SCREEN_PREVIEW'),
                )
                ? LocalCardBookRepository.preview()
                : LocalCardBookRepository())
          : ApiCardBookRepository(_api!.api));
  late final _exchanges =
      widget.cardExchangeRepository ??
      (_api == null
          ? LocalCardExchangeRepository(
              book: _cardBook is LocalCardBookRepository
                  ? _cardBook
                  : LocalCardBookRepository(),
              cards: [exchangePreviewCard()],
            )
          : ApiCardExchangeRepository(_api!.api, _cards));
  late final _interview =
      widget.interviewController ??
      InterviewController(
        _api == null
            ? LocalInterviewRepository(
                _profiles,
                _cards,
                completedPreview:
                    const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') ==
                    'N09',
              )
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
    title: '신이어',
    debugShowCheckedModeBanner: false,
    locale: const Locale('ko', 'KR'),
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('ko', 'KR')],
    theme: SiniearTheme.light,
    initialRoute:
        const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') == 'Q05'
        ? '/card-choice-preview'
        : const [
            'Q03',
            'Q04',
          ].contains(const String.fromEnvironment('PROFILE_SCREEN_PREVIEW'))
        ? '/card-confirm-preview'
        : const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') == 'Q02'
        ? '/card-scan'
        : const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') == 'Q01'
        ? '/card-exchange'
        : [
            'N06',
            'N06-B',
          ].contains(const String.fromEnvironment('PROFILE_SCREEN_PREVIEW'))
        ? '/card-book'
        : const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') == 'N07'
        ? '/received-card-preview'
        : const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') == 'N09-A'
        ? '/interview-start'
        : const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') == 'N09'
        ? '/profile/interview'
        : const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') == 'N04' ||
              const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') == 'N08' ||
              const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') == 'N10' ||
              const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') == 'N12' ||
              const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') == 'O01' ||
              const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') == '001'
        ? '/group-card'
        : const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') == 'N11'
        ? '/profile/appearance-preview'
        : const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') == 'N01'
        ? '/profile'
        : const String.fromEnvironment(
                'PROFILE_SCREEN_PREVIEW',
              ).startsWith('N03') ||
              const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') == 'N05'
        ? '/personal-card'
        : '/',
    builder: (context, child) {
      Widget scoped() => MeetingRepositoryScope(
        repository: _meetings,
        child: ClubAccountScope(
          data: _api?.joinedClubs ?? widget.clubData,
          child: child!,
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
        : widget.showFirstVisitHome && !_profileCompleted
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
        : widget.showMemberHome || _profileCompleted
        ? Builder(
            builder: (context) => MemberHomePage(
              profiles: _profiles,
              cards: _cards,
              meetings: _meetings,
              nickname: _profileNickname ?? widget.nickname ?? '회원',
              refreshMeetings: _api?.refresh,
              onProfile: () => _openProfile(context),
              onCard: () => _openCard(context),
            ),
          )
        : _api == null
        ? Builder(
            builder: (context) => HomePage(
              onAppointments: () =>
                  Navigator.pushNamed(context, '/my-meetings'),
            ),
          )
        : ApiHomePage(repository: _api!),
    routes: {
      '/card-choice-preview': (context) => ShareCardSelectionPage(
        personalCards: _cards,
        groupCards: _groupCards,
        account: () => _exchanges.account,
        onSelected: (choice) => Navigator.pushReplacementNamed(
          context,
          '/card-exchange',
          arguments: choice.id,
        ),
        onCancel: () =>
            Navigator.pushReplacementNamed(context, '/card-exchange'),
      ),
      '/card-confirm-preview': (_) => CardExchangePage(
        token: exchangePreviewToken,
        repository: _exchanges,
        book: _cardBook,
        initialSaved: widget.savedExchangePreview,
      ),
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
      '/card-book': (_) => CardBookPage(
        repository: _cardBook,
        initialFavoritesOnly:
            const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') == 'N06-B',
      ),
      '/received-card-preview': (_) =>
          ReceivedCardPage(repository: _cardBook, cardId: 'book-tree'),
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
        firstVisit:
            const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') == 'N09-A',
      ),
      '/profile': (_) => ProfilePage(
        repository: _profiles,
        cards: _cards,
        groups: _groupCards,
        interview: _interview,
        onSaved: _applyProfile,
        regionLabel: _api?.api.config.regionLabel ?? widget.initialRegion,
        groupCardHelp:
            const String.fromEnvironment('PROFILE_SCREEN_PREVIEW').isNotEmpty
            ? '우리동네 공작소 (회원)'
            : '소속 모임의 명함을 확인해요',
      ),
      '/personal-card': (_) => PersonalCardPage(
        profiles: _profiles,
        cards: _cards,
        onProfileSaved: _applyProfile,
        regionLabel: _api?.api.config.regionLabel ?? widget.initialRegion,
        openVisibilityOnStart:
            const String.fromEnvironment('PROFILE_SCREEN_PREVIEW') == 'N05',
        initialStyle: switch (const String.fromEnvironment(
          'PROFILE_SCREEN_PREVIEW',
        )) {
          'N03-B' => SiniearPersonalCardStyle.pattern,
          'N03-C' => SiniearPersonalCardStyle.gradient,
          _ => null,
        },
      ),
      '/group-card': (context) => GroupCardPage(
        repository: _groupCards,
        newTitleNotice:
            [
              'O01',
              '001',
            ].contains(const String.fromEnvironment('PROFILE_SCREEN_PREVIEW'))
            ? const NewTitleNotice(
                membershipId: 'membership-walking',
                titleId: 'regular-walking',
              )
            : null,
        openEditorOnStart: [
          'N10',
          'N12',
        ].contains(const String.fromEnvironment('PROFILE_SCREEN_PREVIEW')),
        initialGroupId:
            [
              'N08',
              'N12',
              'O01',
              '001',
            ].contains(const String.fromEnvironment('PROFILE_SCREEN_PREVIEW'))
            ? 'walking'
            : null,
        onPersonalCard: () => _openCard(context),
      ),
      '/profile/appearance-preview': (_) => ManualProfilePage(
        repository: _profiles,
        editing: true,
        openAppearanceOnStart: true,
      ),
      '/profile/create': (_) => ManualProfilePage(
        repository: _profiles,
        regionLabel: _api?.api.config.regionLabel ?? widget.initialRegion,
      ),
      '/design-system': (_) => const DesignSystemPreviewPage(),
      '/design-system/new': (_) => const RedesignPreviewPage(),
      '/meetings/redesign-preview': (_) => const MeetingRedesignPreviewPage(),
      '/explore': (_) => _api == null
          ? ExplorePage(clubData: widget.clubData)
          : ApiExplorePage(repository: _api!),
      '/clubs': (_) => _api == null
          ? ExplorePage(initialTab: ExploreTab.clubs, clubData: widget.clubData)
          : ApiExplorePage(repository: _api!, tab: ExploreTab.clubs),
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
