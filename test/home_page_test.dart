import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/features/explore/explore_page.dart';
import 'package:siniear_fe/features/meetings/my_meetings_page.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/home/home_data.dart';
import 'package:siniear_fe/features/home/home_page.dart';
import 'package:siniear_fe/main.dart';
import 'package:siniear_fe/features/meetings/meeting_detail_page.dart';

void main() {
  setUpAll(() async {
    final fonts = FontLoader('Pretendard');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/Pretendard-$weight.otf'));
    }
    await fonts.load();
  });

  void setScreen(
    WidgetTester tester,
    Size size, {
    double top = 0,
    double bottom = 0,
  }) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = FakeViewPadding(top: top, bottom: bottom);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
  }

  testWidgets('App opens the Figma home with all original icon slots', (
    tester,
  ) async {
    setScreen(tester, const Size(400, 1040), top: 32);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(key: key, child: const SiniearApp()),
    );
    await tester.pumpAndSettle();
    expect(find.text('반가워요, 햇살산책님'), findsOneWidget);
    expect(find.text('함께 걷는 저녁 산책'), findsOneWidget);
    expect(find.text('아침 공원 산책'), findsOneWidget);
    expect(find.byType(SvgPicture), findsNWidgets(8));
    expect(find.text('안부전화'), findsNothing);
    for (final icon in tester.widgetList<SvgPicture>(find.byType(SvgPicture))) {
      expect(icon.width, 24);
      expect(icon.height, 24);
    }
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
          'build/home_preview.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });

  testWidgets(
    'Meeting tab opens M01 first and Find opens M02, preserving the main page on back',
    (tester) async {
      setScreen(tester, const Size(400, 1040));
      await tester.pumpWidget(const SiniearApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('모임'));
      await tester.pumpAndSettle();
      expect(find.byType(MyMeetingsPage), findsOneWidget);
      expect(find.byType(ExplorePage), findsNothing);
      expect(find.text('내 모임 및 일정'), findsOneWidget);
      await tester.tap(find.text('모임 찾기'));
      await tester.pumpAndSettle();
      expect(find.byType(ExplorePage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(MyMeetingsPage), findsOneWidget);
      await tester.tap(find.text('홈'));
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Schedule opens the redesigned meeting calendar and returns home',
    (tester) async {
      setScreen(tester, const Size(400, 1040));
      await tester.pumpWidget(const SiniearApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('내 일정 확인하기'));
      await tester.pumpAndSettle();
      expect(find.byType(MyMeetingsPage), findsOneWidget);
      expect(find.text('내 모임 및 일정'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(MyMeetingsPage), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Recommendation opens the matching meeting detail', (
    tester,
  ) async {
    setScreen(tester, const Size(400, 1040));
    await tester.pumpWidget(const SiniearApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('아침 공원 산책'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(MeetingDetailPage),
        matching: find.text('아침 공원 산책'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(MeetingDetailPage),
        matching: find.text('11월 12일 (목) 오전 10시'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Settings opens logout and returns to Home without changing selection',
    (tester) async {
      setScreen(tester, const Size(400, 1040));
      await tester.pumpWidget(const SiniearApp());
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('설정'));
      await tester.pumpAndSettle();
      expect(find.text('로그아웃'), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, '로그아웃'))
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('‹  이전 화면으로'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('홈'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<SiniearProfileNavigation>(
              find.byType(SiniearProfileNavigation),
            )
            .selected,
        SiniearProfileDestination.home,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Large text, narrow screen and bottom inset allow scrolling to all content',
    (tester) async {
      setScreen(tester, const Size(320, 800), top: 24, bottom: 24);
      await tester.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const HomePage(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.byType(SiniearMeetingCard),
        350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('아침 공원 산책'));
      await tester.pumpAndSettle();
      expect(find.byType(MeetingDetailPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(MeetingDetailPage), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Home renders supplied data instead of hardcoded widget text', (
    tester,
  ) async {
    setScreen(tester, const Size(400, 1040));
    const data = HomeData(
      nickname: '이웃',
      region: '서울 마포구',
      today: '11월 17일 화요일',
      appointmentTitle: '동네 한 바퀴',
      appointmentTime: '오전 9시 · 30분',
      appointmentLocation: '공원 입구',
      recommendation: MeetingSummary(
        category: '독서',
        title: '함께 읽어요',
        when: '토요일 오후 2시',
        where: '동네 도서관',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        home: const HomePage(data: data),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('반가워요, 이웃님'), findsOneWidget);
    expect(find.text('동네 한 바퀴'), findsOneWidget);
    expect(find.text('함께 읽어요'), findsOneWidget);
    expect(find.text('아침 공원 산책'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
