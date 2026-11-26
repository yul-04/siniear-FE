import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/explore/explore_data.dart';
import 'package:siniear_fe/features/explore/explore_page.dart';
import 'package:siniear_fe/features/home/home_page.dart';
import 'package:siniear_fe/main.dart';
import 'package:siniear_fe/features/meetings/meeting_detail_page.dart';
import 'package:siniear_fe/features/meetings/meeting_create_page.dart';
import 'package:siniear_fe/features/meetings/my_meetings_page.dart';

void main() {
  setUpAll(() async {
    for (final (family, files) in const [
      (
        'Pretendard',
        [
          'Pretendard-Regular.otf',
          'Pretendard-Medium.otf',
          'Pretendard-Bold.otf',
        ],
      ),
      ('Noto Sans KR', ['NotoSansKR-Regular.otf', 'NotoSansKR-Medium.otf']),
    ]) {
      final loader = FontLoader(family);
      for (final file in files) {
        loader.addFont(rootBundle.load('assets/fonts/$file'));
      }
      await loader.load();
    }
    final icons = FontLoader('MaterialIcons');
    icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  void screen(
    WidgetTester tester, {
    Size size = const Size(400, 1040),
    double top = 32,
    double bottom = 0,
  }) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = FakeViewPadding(top: top, bottom: bottom);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
  }

  Widget exploreApp({ExploreData data = ExploreData.sample}) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: SiniearTheme.light,
    home: ExplorePage(data: data),
  );

  testWidgets(
    'Figma default screen renders tabs, search, filters and two meeting cards',
    (tester) async {
      screen(tester);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(key: key, child: exploreApp()));
      await tester.pumpAndSettle();
      expect(find.text('가까운 모임 12개'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(SiniearFilterRow)).dy,
        lessThan(tester.getTopLeft(find.byType(TextField)).dy),
      );
      expect(find.byType(SiniearMeetingCard), findsNWidgets(2));
      expect(find.text('＋ 번개모임 만들기'), findsOneWidget);
      expect(tester.getSize(find.byType(SiniearProfileNavigation)).height, 88);
      expect(
        tester
            .widget<SiniearProfileNavigation>(
              find.byType(SiniearProfileNavigation),
            )
            .selected,
        SiniearProfileDestination.meetings,
      );
      expect(find.byType(SvgPicture), findsNWidgets(6));
      for (final icon in find.byType(SvgPicture).evaluate()) {
        expect(tester.getSize(find.byWidget(icon.widget)), const Size(24, 24));
      }
      expect(tester.takeException(), isNull);
      if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await Directory('build').create(recursive: true);
          await File(
            'build/explore_preview.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    },
  );

  testWidgets(
    'Search and interests combine, clear and recover from empty results',
    (tester) async {
      screen(tester);
      await tester.pumpWidget(exploreApp());
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '그림');
      await tester.pumpAndSettle();
      expect(find.text('가까운 모임 1개'), findsOneWidget);
      expect(find.text('도란도란 그림 교실'), findsOneWidget);
      expect(find.text('아침 공원 산책'), findsNothing);
      await tester.tap(find.widgetWithText(OutlinedButton, '산책'));
      await tester.pumpAndSettle();
      expect(find.text('가까운 모임 0개'), findsOneWidget);
      expect(find.text('조건에 맞는 모임이 없어요.'), findsOneWidget);
      await tester.tap(find.text('검색 조건 초기화'));
      await tester.pumpAndSettle();
      expect(find.text('가까운 모임 12개'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      await tester.enterText(find.byType(TextField), '보라매공원   산책');
      await tester.pumpAndSettle();
      expect(find.text('가까운 모임 1개'), findsOneWidget);
      await tester.tap(find.byTooltip('검색어 지우기'));
      await tester.pumpAndSettle();
      expect(find.byType(SiniearMeetingCard), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Region selection filters records and reset restores the initial district',
    (tester) async {
      screen(tester);
      await tester.pumpWidget(exploreApp());
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('지역 선택'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '관악구'));
      await tester.pumpAndSettle();
      expect(find.text('관악구'), findsOneWidget);
      expect(find.text('가까운 모임 0개'), findsOneWidget);
      await tester.tap(find.text('검색 조건 초기화'));
      await tester.pumpAndSettle();
      expect(find.text('동작구'), findsOneWidget);
      expect(find.byType(SiniearMeetingCard), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Each card opens its own detail and closes', (tester) async {
    screen(tester);
    await tester.pumpWidget(exploreApp());
    await tester.pumpAndSettle();
    for (final title in ['아침 공원 산책', '도란도란 그림 교실']) {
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
      expect(find.byType(MeetingDetailPage), findsNothing);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Home shortcuts open Explore while the meetings navigation opens M01',
    (tester) async {
      screen(tester);
      await tester.pumpWidget(const SiniearApp());
      await tester.pumpAndSettle();
      for (final label in ['모임 찾기', '더보기', '모임']) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        if (label == '모임') {
          expect(find.byType(MyMeetingsPage), findsOneWidget);
          await tester.tap(find.text('모임 찾기'));
          await tester.pumpAndSettle();
        }
        expect(find.byType(ExplorePage), findsOneWidget);
        await tester.tap(find.text('홈'));
        await tester.pumpAndSettle();
        expect(find.byType(HomePage), findsOneWidget);
        expect(find.byType(ExplorePage), findsNothing);
        expect(
          Navigator.of(tester.element(find.byType(HomePage))).canPop(),
          isFalse,
        );
      }
      await tester.tap(find.text('모임 찾기'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Future feature actions give feedback without changing selected tab',
    (tester) async {
      screen(tester);
      await tester.pumpWidget(exploreApp());
      await tester.pumpAndSettle();
      for (final (target, message) in [
        (find.byTooltip('설정'), '설정 화면을 준비하고 있어요.'),
      ]) {
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(find.text(message), findsOneWidget);
        ScaffoldMessenger.of(
          tester.element(find.byType(ExplorePage)),
        ).removeCurrentSnackBar();
        await tester.pumpAndSettle();
      }
      expect(
        tester
            .widget<SiniearProfileNavigation>(
              find.byType(SiniearProfileNavigation),
            )
            .selected,
        SiniearProfileDestination.meetings,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Narrow screen at 2x text keeps search, filters and creation usable',
    (tester) async {
      screen(tester, size: const Size(320, 800), top: 24, bottom: 24);
      await tester.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const ExplorePage(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.widgetWithText(OutlinedButton, '운동'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '운동'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('검색 조건 초기화'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('검색 조건 초기화'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('＋ 번개모임 만들기'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('＋ 번개모임 만들기'));
      await tester.pumpAndSettle();
      expect(find.byType(MeetingCreatePage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'Supplied records match query words, interest and district together',
    () {
      const meeting = ExploreMeeting(
        id: 'exercise',
        interest: MeetingInterest.exercise,
        title: '공원 체조',
        when: '오전 9시',
        location: '동네 공원',
        participants: 2,
        capacity: 6,
        district: '관악구',
      );
      expect(meeting.matches('공원 체조', MeetingInterest.exercise, '관악구'), isTrue);
      expect(meeting.matches('없는단어', MeetingInterest.all, '관악구'), isFalse);
      expect(meeting.matches('공원', MeetingInterest.hobby, '관악구'), isFalse);
      expect(meeting.matches('공원', MeetingInterest.all, '동작구'), isFalse);
    },
  );
}
