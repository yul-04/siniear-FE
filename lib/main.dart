import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/auth_gate.dart';
import 'features/auth/kakao_login.dart';
import 'features/auth/login_page.dart';
import 'features/auth/onboarding_preview.dart';
import 'api/api_config.dart';
import 'api/api_client.dart';
import 'api/api_meeting_repository.dart';
import 'api/api_pages.dart';

import 'design_system/design_system.dart';
import 'design_system/preview_page.dart';
import 'design_system/redesign/preview_page.dart';
import 'features/home/home_page.dart';
import 'features/home/first_visit_home_page.dart';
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

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
          nickname: auth.nickname,
        ),
        previewBuilder: kDebugMode ? (_) => const SiniearApp() : null,
      ),
    );
    return;
  }
  runApp(
    SiniearApp(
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
  });
  final ApiConfig? apiConfig;
  final ApiClient? apiClient;
  final bool showFirstVisitHome;
  final String? nickname;
  final String? initialRegion;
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
        : widget.showFirstVisitHome
        ? FirstVisitHomePage(
            nickname: widget.nickname ?? '회원',
            region:
                _api?.api.config.regionLabel ??
                widget.initialRegion ??
                '서울 동작구',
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
