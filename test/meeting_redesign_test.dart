import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/explore/club_detail_page.dart';
import 'package:siniear_fe/features/explore/club_account_scope.dart';
import 'package:siniear_fe/features/explore/club_meetings_data.dart';
import 'package:siniear_fe/features/meetings/meeting_redesign_preview.dart';
import 'package:siniear_fe/features/meetings/meeting_repository.dart';
import 'package:siniear_fe/features/meetings/meeting_data.dart';
import 'package:siniear_fe/features/meetings/my_meetings_page.dart';
import 'package:siniear_fe/features/meetings/meeting_detail_page.dart';
import 'package:siniear_fe/features/meetings/meeting_create_page.dart';
import 'package:siniear_fe/features/explore/explore_page.dart';
import 'package:siniear_fe/features/explore/club_directory_page.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';

class RemoteClubRepository extends InMemoryMeetingRepository {
  @override
  bool get isRemote => true;
}

void main() {
  MeetingSnapshot dated(String id, DateTime start, {String? status}) =>
      MeetingSnapshot(
        meeting: MeetingDetail(
          id: id,
          title: id,
          category: '산책',
          when: '일정',
          location: '공원',
          participants: 1,
          capacity: 6,
          startAt: start,
          endAt: start.add(const Duration(hours: 1)),
          status: status,
        ),
        participants: 1,
        registration: MeetingRegistration.confirmed,
      );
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
    final icons = FontLoader('MaterialIcons');
    icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  void screen(WidgetTester tester, [Size size = const Size(400, 1040)]) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = const FakeViewPadding(top: 32);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetPadding);
  }

  Future<void> capture(WidgetTester tester, GlobalKey key, int number) async {
    if (!const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) return;
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'build/m${number.toString().padLeft(2, '0')}_preview.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  testWidgets(
    'All requested meeting screens open from the local review catalogue, excluding M17',
    (tester) async {
      screen(tester);
      for (final (number, height) in [
        (1, 1040),
        (2, 1040),
        (3, 1040),
        (4, 1040),
        (5, 1312),
        (6, 1416),
        (7, 1256),
        (8, 1328),
        (9, 1040),
        (10, 1040),
        (11, 1040),
        (12, 1040),
        (13, 1040),
        (14, 968),
        (15, 1040),
        (16, 1312),
        (18, 1040),
        (19, 1040),
        (20, 1040),
        (21, 1040),
        (22, 1040),
      ]) {
        tester.view.physicalSize = Size(400, height.toDouble());
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              key: UniqueKey(),
              theme: SiniearTheme.light,
              home: const ClubAccountScope(
                data: ClubMeetingsData.sample,
                child: MeetingRedesignPreviewPage(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final target = find.textContaining(
          'M${number.toString().padLeft(2, '0')} ·',
        );
        await tester.scrollUntilVisible(target, 300, maxScrolls: 30);
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
        await tester.pump();
        expect(find.text('M01–M22 화면 미리보기').hitTestable(), findsNothing);
        if (number == 9) expect(find.text('동호회 선택'), findsOneWidget);
        if (number == 10) {
          expect(find.text('가입한 동호회가 없어요'), findsOneWidget);
          expect(
            tester
                .getSize(find.byKey(const ValueKey('empty-managed-clubs')))
                .height,
            144,
          );
        }
        if (number == 14) {
          expect(find.text('동호회 배지 관리'), findsNothing);
          expect(find.text('동호회 모임 만들기'), findsOneWidget);
        }
        if (number == 15) {
          expect(find.text('＋ 동호회 모임 만들기'), findsOneWidget);
          expect(find.text('모임장 계정 · 일정 작성 가능'), findsNothing);
        }
        if ([1, 2, 3, 4, 5, 6, 15, 16, 18].contains(number)) {
          expect(find.byType(SiniearProfileNavigation), findsOneWidget);
          expect(
            find.text('명함첩').hitTestable(),
            findsOneWidget,
            reason: 'M$number navigation',
          );
        }
        await capture(tester, key, number);
        expect(tester.takeException(), isNull, reason: 'M$number');
      }
    },
  );
  testWidgets(
    'Calendar selects actual registration dates, crosses months and separates canceled schedules',
    (tester) async {
      screen(tester);
      final repo = InMemoryMeetingRepository(
        initial: [
          dated('오늘 산책', DateTime(2026, 11, 11, 16)),
          dated('내일 산책', DateTime(2026, 11, 12, 10)),
          dated('지난 산책', DateTime(2026, 11, 10, 10)),
          dated('관리자가 취소한 모임', DateTime(2026, 11, 13, 10), status: 'canceled'),
        ],
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: MyMeetingsPage(repository: repo, today: DateTime(2026, 11, 11)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SiniearMeetingCard, '오늘 산책'), findsOneWidget);
      expect(find.text('내일 산책'), findsNothing);
      expect(find.textContaining('다음 일정'), findsNothing);
      expect(find.text('관리자가 취소한 모임'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('meeting-date-2026-11-12')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SiniearMeetingCard, '내일 산책'), findsOneWidget);
      expect(find.text('오늘 산책'), findsNothing);
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('›'));
        await tester.pumpAndSettle();
      }
      expect(find.text('2026년 12월'), findsOneWidget);
      await tester.tap(find.text('취소됨'));
      await tester.pumpAndSettle();
      expect(find.text('관리자가 취소한 모임'), findsOneWidget);
      expect(find.text('모임 취소됨'), findsOneWidget);
      expect(
        find.widgetWithText(FilledButton, '모임 찾기').hitTestable(),
        findsOneWidget,
      );
      await tester.tap(find.text('지난 일정'));
      await tester.pumpAndSettle();
      expect(find.text('지난 산책'), findsOneWidget);
      expect(
        find.widgetWithText(FilledButton, '모임 찾기').hitTestable(),
        findsOneWidget,
      );
      expect(find.text('관리자가 취소한 모임'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Lightning and club tabs retain the same new navigation', (
    tester,
  ) async {
    screen(tester);
    await tester.pumpWidget(
      MaterialApp(theme: SiniearTheme.light, home: const ExplorePage()),
    );
    await tester.pumpAndSettle();
    for (final label in ['동호회', '번개모임']) {
      await tester.tap(find.widgetWithText(OutlinedButton, label));
      await tester.pumpAndSettle();
      expect(find.byType(SiniearProfileNavigation), findsOneWidget);
      expect(find.byType(SiniearBottomNavigation), findsNothing);
      expect(find.text('명함첩'), findsOneWidget);
      expect(find.text('내 프로필'), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Club directory combines local keywords and query and opens matching detail',
    (tester) async {
      screen(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ClubDirectoryPage(
            data: const ClubMeetingsData(memberships: [], meetings: []),
            publicClubs: ClubMeetingsData.sample.memberships,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '취미'));
      await tester.pumpAndSettle();
      expect(find.text('도란도란 그림 동호회'), findsOneWidget);
      expect(find.text('동작구 걷기 동호회'), findsNothing);
      await tester.enterText(find.byType(TextField), '없는 검색어');
      await tester.pumpAndSettle();
      expect(find.text('검색 조건에 맞는 동호회가 없어요.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '동작구');
      await tester.pumpAndSettle();
      await tester.tap(find.text('도란도란 그림 동호회'));
      await tester.pumpAndSettle();
      expect(find.byType(ClubDetailPage), findsOneWidget);
      expect(find.text('동호회 가입 신청하기'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Joining moves only to pending and never exposes member meetings',
    (tester) async {
      screen(tester);
      final repo = InMemoryMeetingRepository();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: SiniearTheme.light,
          home: ClubDetailPage(
            club: ClubMeetingsData.sample.memberships.first,
            status: ClubDetailStatus.visitor,
            repository: repo,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('동호회 모임 일정'), findsNothing);
      await tester.tap(find.text('동호회 가입 신청하기'));
      await tester.pumpAndSettle();
      expect(find.text('가입 신청을 보냈어요'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, '가입 승인 대기 중'),
            )
            .onPressed,
        isNull,
      );
      expect(find.text('동호회 모임 일정'), findsNothing);
      expect(find.text('동호회 모임 만들기'), findsNothing);
    },
  );
  testWidgets('Remote clubs never claim a successful unsupported join', (
    tester,
  ) async {
    screen(tester);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: SiniearTheme.light,
        home: ClubDetailPage(
          club: ClubMeetingsData.sample.memberships.first,
          status: ClubDetailStatus.visitor,
          repository: RemoteClubRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('동호회 가입 신청하기'));
    await tester.pumpAndSettle();
    expect(find.textContaining('가입 신청은 아직 전송되지 않았어요'), findsOneWidget);
    expect(find.text('가입 신청을 보냈어요'), findsNothing);
  });
  testWidgets(
    'Approved members see their club schedules and can open creation',
    (tester) async {
      screen(tester);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: SiniearTheme.light,
          home: ClubDetailPage(
            club: ClubMeetingsData.sample.memberships.first,
            status: ClubDetailStatus.member,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('아침 공원 산책'), findsOneWidget);
      expect(find.text('함께 그리는 수채화'), findsNothing);
      expect(find.text('동호회 모임 만들기'), findsOneWidget);
      await tester.tap(find.text('동호회 모임 만들기'));
      await tester.pumpAndSettle();
      expect(find.byType(MeetingCreatePage), findsOneWidget);
      expect(find.text('동호회 배지 관리'), findsNothing);
    },
  );
  testWidgets(
    'Cancellation history opens the same detail and reapplication updates the tab',
    (tester) async {
      screen(tester, const Size(400, 1488));
      final repo = InMemoryMeetingRepository(
        initial: [
          MeetingSnapshot.initial(
            MeetingDetail.sample,
          ).copy(registration: MeetingRegistration.canceled),
        ],
      );
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: SiniearTheme.light,
          home: MyMeetingsPage(
            repository: repo,
            initialTab: MyMeetingTab.canceled,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('아침 공원 산책'));
      await tester.pumpAndSettle();
      expect(find.byType(MeetingDetailPage), findsOneWidget);
      await tester.ensureVisible(find.text('참가 신청'));
      await tester.tap(find.text('참가 신청'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('아침 공원 산책'), findsNothing);
      await tester.tap(find.text('신청 완료'));
      await tester.pumpAndSettle();
      expect(find.text('아침 공원 산책'), findsOneWidget);
    },
  );
}
