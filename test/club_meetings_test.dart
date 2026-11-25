import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/features/meetings/meeting_detail_page.dart';
import 'package:siniear_fe/features/explore/club_directory_page.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/explore/club_meetings_data.dart';
import 'package:siniear_fe/features/explore/explore_page.dart';
import 'package:siniear_fe/features/home/home_page.dart';
import 'package:siniear_fe/main.dart';

void main() {
  setUpAll(() async {
    for (final (family, prefix) in [
      ('Pretendard', 'Pretendard'),
      ('Noto Sans KR', 'NotoSansKR'),
    ]) {
      final fonts = FontLoader(family);
      for (final weight in ['Regular', 'Medium', 'Bold']) {
        fonts.addFont(rootBundle.load('assets/fonts/$prefix-$weight.otf'));
      }
      await fonts.load();
    }
  });

  void screen(
    WidgetTester tester, {
    Size size = const Size(400, 1040),
    double bottom = 0,
  }) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = FakeViewPadding(top: 32, bottom: bottom);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
  }

  Widget clubsApp({ClubMeetingsData data = ClubMeetingsData.sample}) =>
      MaterialApp(
        theme: SiniearTheme.light,
        debugShowCheckedModeBanner: false,
        home: ExplorePage(initialTab: ExploreTab.clubs, clubData: data),
      );

  testWidgets(
    'Screen 12 matches club typography, filter widths and card geometry',
    (tester) async {
      screen(tester);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(key: key, child: clubsApp()));
      await tester.pumpAndSettle();
      expect(find.text('가입한 동호회 회원들과 함께'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(SiniearFilterRow)).dy,
        lessThan(tester.getTopLeft(find.text('다른 동호회 이름이나 관심사 검색')).dy),
      );
      expect(find.text('동작구 걷기 동호회 · 회원 전용'), findsOneWidget);
      expect(find.text('도란도란 그림 동호회 · 회원 전용'), findsOneWidget);
      expect(find.text('함께 그리는 수채화'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.byTooltip('설정'), findsNothing);
      expect(find.text('＋ 번개모임 만들기'), findsNothing);
      expect(find.byType(SvgPicture), findsNWidgets(4));
      for (final icon in find.byType(SvgPicture).evaluate()) {
        expect(tester.getSize(find.byWidget(icon.widget)), const Size(24, 24));
      }
      for (final card in find.byType(SiniearMeetingCard).evaluate()) {
        expect(tester.getSize(find.byWidget(card.widget)).height, 168);
      }
      expect(
        tester.getSize(find.widgetWithText(OutlinedButton, '걷기 동호회')).width,
        greaterThanOrEqualTo(128),
      );
      expect(
        tester
            .widget<SiniearChoiceButton>(
              find.widgetWithText(SiniearChoiceButton, '걷기 동호회'),
            )
            .textStyle,
        SiniearTypography.formMedium,
      );
      expect(tester.getSize(find.byType(SiniearProfileNavigation)).height, 88);
      expect(tester.takeException(), isNull);
      if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await Directory('build').create(recursive: true);
          await File(
            'build/club_meetings_preview.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    },
  );

  testWidgets('Club filters show the matching records and all restores both', (
    tester,
  ) async {
    screen(tester);
    await tester.pumpWidget(clubsApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('걷기 동호회'));
    await tester.pumpAndSettle();
    expect(find.text('아침 공원 산책'), findsOneWidget);
    expect(find.text('함께 그리는 수채화'), findsNothing);
    await tester.tap(find.text('그림 동호회'));
    await tester.pumpAndSettle();
    expect(find.text('아침 공원 산책'), findsNothing);
    expect(find.text('함께 그리는 수채화'), findsOneWidget);
    await tester.tap(find.text('전체'));
    await tester.pumpAndSettle();
    expect(find.byType(SiniearMeetingCard), findsNWidgets(2));
  });

  testWidgets(
    'Tab switching preserves lightning search and joined club filter',
    (tester) async {
      screen(tester);
      await tester.pumpWidget(const SiniearApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('모임 찾기'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '그림');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '동호회'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('걷기 동호회'));
      await tester.pumpAndSettle();
      expect(find.text('함께 그리는 수채화'), findsNothing);
      await tester.tap(find.widgetWithText(OutlinedButton, '번개모임'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '그림',
      );
      expect(find.text('도란도란 그림 교실'), findsOneWidget);
      expect(find.text('아침 공원 산책'), findsNothing);
      await tester.tap(find.widgetWithText(OutlinedButton, '동호회'));
      await tester.pumpAndSettle();
      expect(find.text('아침 공원 산책'), findsOneWidget);
      expect(find.text('함께 그리는 수채화'), findsNothing);
      expect(
        Navigator.of(tester.element(find.byType(ExplorePage))).canPop(),
        isTrue,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(
        Navigator.of(tester.element(find.byType(HomePage))).canPop(),
        isFalse,
      );
    },
  );

  testWidgets(
    'Club cards open the correct summary and search gives follow-up feedback',
    (tester) async {
      screen(tester);
      await tester.pumpWidget(clubsApp());
      await tester.pumpAndSettle();
      for (final title in ['아침 공원 산책', '함께 그리는 수채화']) {
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(MeetingDetailPage),
            matching: find.text(title),
          ),
          findsOneWidget,
        );
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('다른 동호회 이름이나 관심사 검색'));
      await tester.pumpAndSettle();
      expect(find.byType(ClubDirectoryPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Pending memberships and foreign club records stay out of the list',
    (tester) async {
      screen(tester);
      const data = ClubMeetingsData(
        memberships: [
          ClubMembership(
            id: 'pending',
            name: '승인 대기 동호회',
            filterLabel: '승인 대기',
            status: ClubMembershipStatus.pending,
          ),
        ],
        meetings: [
          ClubMeeting(
            id: 'pending-meeting',
            clubId: 'pending',
            title: '대기 중 비공개 모임',
            when: '내일',
            location: '공원',
            participants: 1,
          ),
          ClubMeeting(
            id: 'foreign',
            clubId: 'not-joined',
            title: '미가입 비공개 모임',
            when: '내일',
            location: '공원',
            participants: 1,
          ),
        ],
      );
      await tester.pumpWidget(clubsApp(data: data));
      await tester.pumpAndSettle();
      expect(find.text('아직 가입한 동호회가 없어요.'), findsOneWidget);
      expect(find.text('가입 승인 후 동호회 모임을 볼 수 있어요.'), findsOneWidget);
      expect(find.byType(SiniearMeetingCard), findsNothing);
      expect(find.text('승인 대기'), findsNothing);
      expect(find.text('대기 중 비공개 모임'), findsNothing);
      expect(find.text('미가입 비공개 모임'), findsNothing);
      await tester.tap(find.text('다른 동호회 찾기'));
      await tester.pumpAndSettle();
      expect(find.byType(ClubDirectoryPage), findsOneWidget);
    },
  );

  testWidgets(
    'An approved club with no meetings has a recoverable empty state',
    (tester) async {
      screen(tester);
      final sample = ClubMeetingsData.sample;
      final data = ClubMeetingsData(
        memberships: [
          ...sample.memberships,
          const ClubMembership(
            id: 'empty',
            name: '독서 동호회',
            filterLabel: '독서 동호회',
          ),
        ],
        meetings: sample.meetings,
      );
      await tester.pumpWidget(clubsApp(data: data));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('독서 동호회'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('독서 동호회'));
      await tester.pumpAndSettle();
      expect(find.text('예정된 모임이 없어요.'), findsOneWidget);
      await tester.tap(find.text('전체 동호회 모임 보기'));
      await tester.pumpAndSettle();
      expect(find.byType(SiniearMeetingCard), findsNWidgets(2));
    },
  );

  testWidgets(
    'Narrow screen with 2x text keeps club filtering and summaries usable',
    (tester) async {
      screen(tester, size: const Size(320, 800), bottom: 24);
      await tester.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const ExplorePage(initialTab: ExploreTab.clubs),
        ),
      );
      await tester.pumpAndSettle();
      if (find.text('그림 동호회').evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          find.text('그림 동호회'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await tester.ensureVisible(find.text('그림 동호회'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('그림 동호회'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('함께 그리는 수채화'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('함께 그리는 수채화'));
      await tester.pumpAndSettle();
      expect(find.byType(MeetingDetailPage), findsOneWidget);
      await tester.ensureVisible(find.text('모임 탐색으로 돌아가기'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'M15 omits removed permission copy and preserves the leader creation action',
    (tester) async {
      screen(tester);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: clubsApp(data: ClubMeetingsData.leaderSample),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('모임장 계정 · 일정 작성 가능'), findsNothing);
      expect(find.byType(SiniearMeetingCard), findsNWidgets(2));
      expect(
        tester.getTopLeft(find.widgetWithText(FilledButton, '＋ 동호회 모임 만들기')).dy,
        776,
      );
      expect(
        tester.getSize(find.widgetWithText(FilledButton, '＋ 동호회 모임 만들기')),
        const Size(352, 56),
      );
      expect(find.byType(SvgPicture), findsNWidgets(4));
      expect(tester.takeException(), isNull);
      if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await Directory('build').create(recursive: true);
          await File(
            'build/club_leader_preview.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    },
  );

  testWidgets(
    'Leader action only targets an approved managed club, including from member-only filter',
    (tester) async {
      screen(tester);
      await tester.pumpWidget(clubsApp(data: ClubMeetingsData.leaderSample));
      await tester.pumpAndSettle();
      await tester.tap(find.text('그림 동호회'));
      await tester.pumpAndSettle();
      expect(find.text('함께 그리는 수채화'), findsOneWidget);
      await tester.tap(find.text('＋ 동호회 모임 만들기'));
      await tester.pumpAndSettle();
      expect(find.text('운영 모임 선택'), findsOneWidget);
      expect(find.text('운영 중인 동호회 1개'), findsOneWidget);
      expect(find.text('도란도란 그림 동호회 모임 작성 화면을 준비하고 있어요.'), findsNothing);
    },
  );

  testWidgets(
    'Members and pending leaders cannot create and role changes update the UI',
    (tester) async {
      screen(tester);
      await tester.pumpWidget(clubsApp(data: ClubMeetingsData.leaderSample));
      await tester.pumpAndSettle();
      expect(find.text('＋ 동호회 모임 만들기'), findsOneWidget);
      await tester.pumpWidget(clubsApp());
      await tester.pumpAndSettle();
      expect(find.text('＋ 동호회 모임 만들기'), findsNothing);
      expect(find.text('모임장 계정 · 일정 작성 가능'), findsNothing);
      const pending = ClubMeetingsData(
        memberships: [
          ClubMembership(
            id: 'pending',
            name: '승인 대기 모임장',
            filterLabel: '대기 중',
            role: ClubRole.leader,
            status: ClubMembershipStatus.pending,
          ),
        ],
        meetings: [],
      );
      await tester.pumpWidget(clubsApp(data: pending));
      await tester.pumpAndSettle();
      expect(find.text('＋ 동호회 모임 만들기'), findsNothing);
      expect(pending.managedClubs, isEmpty);
      expect(pending.canCreateMeeting, isFalse);
    },
  );

  testWidgets(
    'Multiple managed clubs can be chosen and unapproved clubs never appear',
    (tester) async {
      screen(tester);
      final data = ClubMeetingsData(
        memberships: [
          ClubMeetingsData.leaderSample.memberships.first,
          const ClubMembership(
            id: 'painting',
            name: '도란도란 그림 동호회',
            filterLabel: '그림 동호회',
            role: ClubRole.leader,
          ),
          const ClubMembership(
            id: 'pending',
            name: '승인 대기 모임장',
            filterLabel: '대기',
            role: ClubRole.leader,
            status: ClubMembershipStatus.pending,
          ),
        ],
        meetings: ClubMeetingsData.sample.meetings,
      );
      await tester.pumpWidget(clubsApp(data: data));
      await tester.pumpAndSettle();
      await tester.tap(find.text('＋ 동호회 모임 만들기'));
      await tester.pumpAndSettle();
      expect(find.text('운영 중인 동호회 2개'), findsOneWidget);
      expect(find.text('승인 대기 모임장'), findsNothing);
      await tester.tap(find.text('동호회 탐색으로 돌아가기'));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      await tester.tap(find.text('＋ 동호회 모임 만들기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('도란도란 그림 동호회'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      await tester.tap(find.text('선택한 동호회로 계속'));
      await tester.pumpAndSettle();
      expect(find.text('동호회 모임 만들기'), findsOneWidget);
      expect(find.text('도란도란 그림 동호회'), findsOneWidget);
    },
  );

  testWidgets(
    'Account data reaches club tab through Home and survives tab switches',
    (tester) async {
      screen(tester);
      await tester.pumpWidget(
        const SiniearApp(clubData: ClubMeetingsData.leaderSample),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('모임 찾기'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '동호회'));
      await tester.pumpAndSettle();
      expect(find.text('모임장 계정 · 일정 작성 가능'), findsNothing);
      expect(find.text('＋ 동호회 모임 만들기'), findsOneWidget);
      await tester.tap(find.text('걷기 동호회'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '번개모임'));
      await tester.pumpAndSettle();
      expect(find.text('＋ 동호회 모임 만들기'), findsNothing);
      await tester.tap(find.widgetWithText(OutlinedButton, '동호회'));
      await tester.pumpAndSettle();
      expect(find.text('＋ 동호회 모임 만들기'), findsOneWidget);
      expect(find.text('함께 그리는 수채화'), findsNothing);
      await tester.tap(find.text('홈'));
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
    },
  );

  testWidgets(
    'Leader creation remains reachable on a narrow screen with 2x text',
    (tester) async {
      screen(tester, size: const Size(320, 800), bottom: 24);
      await tester.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const ExplorePage(
            initialTab: ExploreTab.clubs,
            clubData: ClubMeetingsData.leaderSample,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('＋ 동호회 모임 만들기'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('＋ 동호회 모임 만들기'));
      await tester.pumpAndSettle();
      expect(find.text('운영 모임 선택'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('운영 중인 동호회 1개'),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      expect(find.text('운영 중인 동호회 1개'), findsOneWidget);
      await tester.tap(find.text('선택한 동호회로 계속'));
      await tester.pumpAndSettle();
      expect(find.text('동호회 모임 만들기'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
