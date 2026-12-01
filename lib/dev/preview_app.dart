import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import '../app.dart';
import '../design_system/design_system.dart';
import '../design_system/redesign/redesign.dart';
import '../design_system/redesign/preview_page.dart';
import '../features/auth/login_page.dart';
import '../features/auth/onboarding_preview.dart';
import '../features/profile/profile_repository.dart';
import '../features/profile/profile_page.dart';
import '../features/profile/manual_profile_page.dart';
import '../features/profile/personal_card_page.dart';
import '../features/profile/personal_card_repository.dart';
import '../features/profile/group_card_page.dart';
import '../features/profile/group_card_repository.dart';
import '../features/profile/new_title_dialog.dart';
import '../features/profile/interview_repository.dart';
import '../features/card_book/card_book_page.dart';
import '../features/card_book/card_book_repository.dart';
import '../features/card_book/card_qr_preview.dart';
import '../features/card_book/card_exchange_page.dart';
import '../features/card_book/card_exchange_repository.dart';
import '../features/card_book/share_card_selection_page.dart';
import '../features/card_book/received_card_page.dart';
import '../features/explore/club_badge_preview.dart';
import '../features/explore/club_management_preview.dart';
import '../features/explore/club_meetings_data.dart';
import '../features/meetings/meeting_repository.dart';
import '../features/meetings/meeting_data.dart';
import '../features/meetings/meeting_draft.dart';
import '../features/meetings/meeting_redesign_preview.dart';
import 'previews/core_controls_preview.dart';
import 'previews/encouragement_preview.dart';

Widget _standalone(Widget home) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: SiniearTheme.light,
  locale: const Locale('ko', 'KR'),
  supportedLocales: const [Locale('ko', 'KR')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: home,
);

String _profileRoute(String code) => switch (code) {
  'Q05' => '/card-choice-preview',
  'Q03' || 'Q04' => '/card-confirm-preview',
  'Q02' => '/card-scan',
  'Q01' => '/card-exchange',
  'N06' || 'N06-B' => '/card-book',
  'N07' => '/received-card-preview',
  'N09-A' => '/interview-start',
  'N09' => '/profile/interview',
  'N04' || 'N08' || 'N10' || 'N12' || 'O01' || '001' => '/group-card',
  'N11' => '/profile/appearance-preview',
  'N01' => '/profile',
  'N03' || 'N03-A' || 'N03-B' || 'N03-C' || 'N05' => '/personal-card',
  _ => '/',
};

LocalGroupCardRepository _gradedGroupCards() {
  final source = LocalGroupCardRepository.preview();
  return LocalGroupCardRepository(
    cards: [
      for (final card in source.cards)
        GroupCardData({
          ...card.values,
          'selected_title_tier': 'gold',
          'fields': {...card.values['fields'] as Map, 'title_tier': 'gold'},
        }, badgeAsset: card.badgeAsset),
    ],
    awardedTitles: {
      for (final entry in source.awardedTitles.entries)
        entry.key: [
          for (var i = 0; i < entry.value.length; i++)
            GroupCardTitle(
              entry.value[i].id,
              entry.value[i].label,
              tier: i == 0
                  ? TitleTier.gold
                  : i == 1
                  ? TitleTier.silver
                  : TitleTier.diamond,
            ),
        ],
    },
  );
}

/// Environment flags, sample accounts and review-only routes live here, rather
/// than in the production entry point or application widget.
Future<Widget> buildPreviewApp({
  String profileScreen = const String.fromEnvironment('PROFILE_SCREEN_PREVIEW'),
  String clubScreen = const String.fromEnvironment('CLUB_SCREEN_PREVIEW'),
  String badgeScreen = const String.fromEnvironment('BADGE_SCREEN_PREVIEW'),
  String onboardingScreen = const String.fromEnvironment('ONBOARDING_PREVIEW'),
  bool login = const bool.fromEnvironment('LOGIN_PREVIEW'),
  bool firstVisit = const bool.fromEnvironment('FIRST_VISIT_PREVIEW'),
  bool manualProfile = const bool.fromEnvironment('PROFILE_PREVIEW'),
  bool home = const bool.fromEnvironment('HOME_PREVIEW'),
  bool meetings = const bool.fromEnvironment('MEETINGS_PREVIEW'),
  bool components = const bool.fromEnvironment('REDESIGN_PREVIEW'),
  bool coreControls = const bool.fromEnvironment('CORE_CONTROLS_PREVIEW'),
  bool leader = const bool.fromEnvironment('DEMO_CLUB_LEADER'),
  bool encouragement = const bool.fromEnvironment('ENCOURAGEMENT_PREVIEW'),
}) async {
  if (encouragement) return _standalone(encouragementPreview());
  if (profileScreen == 'R05') return _standalone(encouragementInboxPreview());
  if (['R07', 'R07-B'].contains(profileScreen)) {
    return _standalone(
      memberEncouragementPreview(empty: profileScreen == 'R07-B'),
    );
  }
  if (clubManagementScreens.containsKey(clubScreen)) {
    return ClubManagementPreviewApp(screen: clubScreen);
  }
  if (['M23', 'M23-1', 'M23-2'].contains(badgeScreen)) {
    return ClubBadgePreviewApp(stage: badgeScreen);
  }
  if (login || onboardingScreen.isNotEmpty) {
    return _standalone(
      onboardingScreen.isEmpty
          ? const LoginPage(onLogin: null)
          : OnboardingPreviewPage(
              startWithRegion: ['4', 'L04'].contains(onboardingScreen),
              completedBuilder: (name, region) => SiniearApp(
                showFirstVisitHome: true,
                nickname: name,
                initialRegion: region.label,
              ),
            ),
    );
  }
  if (manualProfile) {
    return _standalone(ManualProfilePage(repository: LocalProfileRepository()));
  }
  final profiles = LocalProfileRepository(
    initial: ProfileData({
      ...ProfileData.sample.values,
      if (profileScreen.isNotEmpty || home) ...{
        'nickname': '햇살산책',
        'card_name_mode': 'nickname',
        'job_title': '설비 관리',
        'age_band': '60대',
        'intro': '30년간 설비를 돌보며 쌓은 경험을\n이웃과 나누고, 목공을 배우고 싶어요',
        'experience': '설비 관리 30년\n기계 점검과 수리',
        'interests': ['목공', '스마트폰 사진'],
        'activity_goals': ['작은 생활용품 만들기', '경험 나누기'],
      },
      if (home) 'intro': '고치는 손길로\n이웃을 잇는 사람',
    }),
  );
  final cards = LocalPersonalCardRepository(profiles);
  if (['Q01', 'Q02', 'Q05'].contains(profileScreen)) {
    await cards.save(null, const PersonalCardSettings());
  }
  final groups = ['Q01', 'Q02', 'Q05'].contains(profileScreen)
      ? qrPreviewGroups()
      : [
          'N04',
          'N08',
          'N10',
          'N11',
          'N12',
          'O01',
          '001',
        ].contains(profileScreen)
      ? _gradedGroupCards()
      : LocalGroupCardRepository();
  final book = ['N06', 'N06-B', 'N07'].contains(profileScreen)
      ? LocalCardBookRepository.preview()
      : LocalCardBookRepository();
  final exchange = LocalCardExchangeRepository(
    book: book,
    cards: [exchangePreviewCard()],
  );
  final saved = profileScreen == 'Q04'
      ? await exchange.save(exchangePreviewToken)
      : null;
  final interview = InterviewController(
    LocalInterviewRepository(
      profiles,
      cards,
      completedPreview: profileScreen == 'N09',
    ),
    MemoryInterviewStore(),
  );
  final clubs = leader
      ? ClubMeetingsData.leaderSample
      : profileScreen == 'N01'
      ? const ClubMeetingsData(
          memberships: [
            ClubMembership(
              id: 'walking',
              name: '동작구 걷기 동호회',
              filterLabel: '걷기 동호회',
              role: ClubRole.leader,
            ),
            ClubMembership(
              id: 'workshop',
              name: '우리동네 공작소',
              filterLabel: '공작소',
              interest: '목공',
            ),
          ],
          meetings: [],
        )
      : ClubMeetingsData.sample;
  final tomorrow = koreaNow().add(const Duration(days: 1));
  final start = DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 10);
  final repository = InMemoryMeetingRepository(
    memberships: () => clubs.memberships,
    initial: home
        ? [
            MeetingSnapshot(
              meeting: MeetingDetail(
                id: 'home-preview-walk',
                title: '아침 공원 산책',
                category: '번개모임',
                when: '${meetingDateLabel(start)} 오전 10시',
                location: '보라매공원 정문 앞',
                participants: 6,
                capacity: 8,
                startAt: start,
              ),
              participants: 6,
              registration: MeetingRegistration.confirmed,
            ),
          ]
        : [],
  );
  return _PreviewOwner(
    interview: interview,
    child: SiniearApp(
      showFirstVisitHome: firstVisit,
      nickname: firstVisit ? '홍길동' : null,
      profileRepository: profiles,
      cardRepository: cards,
      groupCardRepository: groups,
      cardBookRepository: book,
      cardExchangeRepository: exchange,
      interviewController: interview,
      clubData: clubs,
      meetingRepository: repository,
      initialRoute: _profileRoute(profileScreen),
      homeOverride: meetings
          ? const MeetingRedesignPreviewPage()
          : components
          ? const RedesignPreviewPage()
          : coreControls
          ? const CoreControlsPreviewPage()
          : null,
      routeOverrides: {
        '/card-choice-preview': (context) => ShareCardSelectionPage(
          personalCards: cards,
          groupCards: groups,
          account: () => exchange.account,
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
          repository: exchange,
          book: book,
          initialSaved: saved,
        ),
        '/received-card-preview': (_) =>
            ReceivedCardPage(repository: book, cardId: 'book-tree'),
        '/profile/appearance-preview': (_) => ManualProfilePage(
          repository: profiles,
          editing: true,
          openAppearanceOnStart: true,
        ),
        '/profile': (_) => ProfilePage(
          repository: profiles,
          cards: cards,
          groups: groups,
          interview: interview,
          groupCardHelp: '우리동네 공작소 (회원)',
        ),
        '/personal-card': (_) => PersonalCardPage(
          profiles: profiles,
          cards: cards,
          openVisibilityOnStart: profileScreen == 'N05',
          initialStyle: switch (profileScreen) {
            'N03-B' => SiniearPersonalCardStyle.pattern,
            'N03-C' => SiniearPersonalCardStyle.gradient,
            _ => null,
          },
        ),
        '/group-card': (context) => GroupCardPage(
          repository: groups,
          newTitleNotice: ['O01', '001'].contains(profileScreen)
              ? const NewTitleNotice(
                  membershipId: 'membership-walking',
                  titleId: 'regular-walking',
                )
              : null,
          openEditorOnStart: ['N10', 'N12'].contains(profileScreen),
          initialGroupId: ['N08', 'N12', 'O01', '001'].contains(profileScreen)
              ? 'walking'
              : null,
          onPersonalCard: () => Navigator.pushNamed(context, '/personal-card'),
        ),
        '/card-book': (_) => CardBookPage(
          repository: book,
          initialFavoritesOnly: profileScreen == 'N06-B',
        ),
        '/design-system': (_) => const CoreControlsPreviewPage(),
        '/design-system/new': (_) => const RedesignPreviewPage(),
        '/meetings/redesign-preview': (_) => const MeetingRedesignPreviewPage(),
      },
    ),
  );
}

class _PreviewOwner extends StatefulWidget {
  const _PreviewOwner({required this.interview, required this.child});
  final InterviewController interview;
  final Widget child;
  @override
  State<_PreviewOwner> createState() => _PreviewOwnerState();
}

class _PreviewOwnerState extends State<_PreviewOwner> {
  @override
  void dispose() {
    widget.interview.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
