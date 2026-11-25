import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/calls/calls_data.dart';
import 'package:siniear_fe/features/calls/calls_page.dart';
import 'package:siniear_fe/features/calls/call_schedules_page.dart';
import 'package:siniear_fe/features/calls/call_schedule_form_page.dart';
import 'package:siniear_fe/features/calls/call_detail_page.dart';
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
    final icons = FontLoader('MaterialIcons');
    icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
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

  Widget callsApp({CallsData? data}) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: SiniearTheme.light,
    home: CallsPage(data: data),
  );

  Future<void> capture(WidgetTester tester, GlobalKey key, String path) async {
    if (!const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) return;
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory('build').create(recursive: true);
      await File(path).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  testWidgets('Screen 05 renders Figma next call and record geometry', (
    tester,
  ) async {
    screen(tester);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: callsApp()));
    await tester.pumpAndSettle();
    expect(find.text('11월 17일 (화)\n오후 2시'), findsOneWidget);
    expect(find.text('매주 화·목 · 한국 시간'), findsOneWidget);
    expect(find.byType(SiniearCallHistoryCard), findsNWidgets(2));
    for (final card in find.byType(SiniearCallHistoryCard).evaluate()) {
      expect(tester.getSize(find.byWidget(card.widget)), const Size(352, 120));
    }
    expect(
      tester.getTopLeft(find.widgetWithText(OutlinedButton, '＋ 전화 일정 추가')).dy,
      784,
    );
    expect(
      tester
          .widget<SiniearBottomNavigation>(find.byType(SiniearBottomNavigation))
          .selectedDestination,
      SiniearDestination.calls,
    );
    expect(find.byType(SvgPicture), findsNWidgets(5));
    for (final icon in find.byType(SvgPicture).evaluate()) {
      expect(tester.getSize(find.byWidget(icon.widget)), const Size(24, 24));
    }
    expect(tester.takeException(), isNull);
    await capture(tester, key, 'build/calls_preview.png');
  });

  testWidgets(
    'Status filter selects, handles empty results, cancels and resets',
    (tester) async {
      screen(tester);
      await tester.pumpWidget(callsApp());
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('통화 상태 필터'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '미응답'));
      await tester.pumpAndSettle();
      expect(find.byType(SiniearCallHistoryCard), findsOneWidget);
      expect(find.text('11월 10일 (화) 오후 2시'), findsOneWidget);
      await tester.tap(find.byTooltip('통화 상태 필터'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('닫기'));
      await tester.pumpAndSettle();
      expect(find.byType(SiniearCallHistoryCard), findsOneWidget);
      await tester.tap(find.byTooltip('통화 상태 필터'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '통화 실패'));
      await tester.pumpAndSettle();
      expect(find.text('해당 상태의 통화 기록이 없어요.'), findsOneWidget);
      await tester.tap(find.text('전체 기록 보기'));
      await tester.pumpAndSettle();
      expect(find.byType(SiniearCallHistoryCard), findsNWidgets(2));
      await tester.tap(find.byTooltip('통화 상태 필터'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '통화 완료'));
      await tester.pumpAndSettle();
      expect(find.text('통화 완료 · 12분'), findsOneWidget);
      await tester.tap(find.byTooltip('통화 상태 필터'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '전체 상태'));
      await tester.pumpAndSettle();
      expect(find.byType(SiniearCallHistoryCard), findsNWidgets(2));
    },
  );

  testWidgets(
    'Both management entry points open schedules and toggles update next call',
    (tester) async {
      screen(tester);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(key: key, child: callsApp()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('전화 일정 관리'));
      await tester.pumpAndSettle();
      expect(find.byType(CallSchedulesPage), findsOneWidget);
      await capture(tester, key, 'build/call_schedules_preview.png');
      await tester.tap(find.widgetWithText(OutlinedButton, '끄기'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(OutlinedButton, '켜기'), findsNWidgets(2));
      await tester.tap(find.text('안부전화로 돌아가기'));
      await tester.pumpAndSettle();
      expect(find.text('예정된 안부전화가 없어요.'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, '반복 일정'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '켜기').last);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('11월 21일 (토)\n오전 10시'), findsOneWidget);
      expect(find.text('매주 토 · 한국 시간'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Empty schedules and records still allow management and registration',
    (tester) async {
      screen(tester);
      await tester.pumpWidget(
        callsApp(
          data: const CallsData(schedules: [], records: []),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('예정된 안부전화가 없어요.'), findsOneWidget);
      expect(find.text('아직 통화 기록이 없어요.'), findsOneWidget);
      await tester.tap(find.text('전화 일정 관리'));
      await tester.pumpAndSettle();
      expect(find.text('등록된 전화 일정이 없어요.'), findsOneWidget);
      await tester.tap(find.text('＋ 전화 일정 등록'));
      await tester.pumpAndSettle();
      expect(find.byType(CallScheduleFormPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Home keeps calls entry while redesigned Explore uses meeting navigation',
    (tester) async {
      screen(tester);
      await tester.pumpWidget(const SiniearApp());
      await tester.pumpAndSettle();
      for (final last in [false, true]) {
        await tester.tap(
          last ? find.text('안부전화').last : find.text('안부전화').first,
        );
        await tester.pumpAndSettle();
        expect(find.byType(CallsPage), findsOneWidget);
        await tester.tap(find.text('홈'));
        await tester.pumpAndSettle();
        expect(find.byType(HomePage), findsOneWidget);
      }
      await tester.tap(find.text('모임 찾기'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '그림');
      await tester.pumpAndSettle();
      expect(find.text('안부전화'), findsNothing);
      await tester.tap(find.text('내 모임'));
      await tester.pumpAndSettle();
      expect(find.text('내 모임 및 일정'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ExplorePage), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '그림',
      );
      await tester.tap(find.text('홈'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('안부전화').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('모임 탐색'));
      await tester.pumpAndSettle();
      expect(find.text('내 모임 및 일정'), findsOneWidget);
      await tester.tap(find.text('모임 찾기'));
      await tester.pumpAndSettle();
      expect(find.byType(ExplorePage), findsOneWidget);
      await tester.tap(find.text('홈'));
      await tester.pumpAndSettle();
      expect(
        Navigator.of(tester.element(find.byType(HomePage))).canPop(),
        isFalse,
      );
    },
  );

  testWidgets(
    'Details and add actions open the correct screens without changing records',
    (tester) async {
      screen(tester);
      await tester.pumpWidget(callsApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('11월 12일 (목) 오후 2시'));
      await tester.pumpAndSettle();
      expect(find.byType(CallDetailPage), findsOneWidget);
      expect(find.text('통화 시간 · 12분'), findsOneWidget);
      await tester.tap(find.text('통화 기록으로 돌아가기').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('＋ 전화 일정 추가'));
      await tester.pumpAndSettle();
      expect(find.byType(CallScheduleFormPage), findsOneWidget);
      await tester.tap(find.text('반복 일정으로 돌아가기'));
      await tester.pumpAndSettle();
      expect(find.byType(SiniearCallHistoryCard), findsNWidgets(2));
    },
  );

  testWidgets(
    'Narrow screen at 2x text keeps call records, filters and schedules usable',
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
          home: const CallsPage(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byTooltip('통화 상태 필터'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('통화 상태 필터'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '미응답'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('＋ 전화 일정 추가'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('＋ 전화 일정 추가'));
      await tester.pumpAndSettle();
      expect(find.byType(CallScheduleFormPage), findsOneWidget);
      await tester.tap(find.text('반복 일정으로 돌아가기'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('전화 일정 관리'),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('전화 일정 관리'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.widgetWithText(OutlinedButton, '끄기'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '끄기'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(OutlinedButton, '켜기'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'Next call uses earliest enabled schedule and records keep summary states',
    () {
      final sample = CallsData.sample;
      final reversed = CallsData(
        schedules: [
          sample.schedules.last.withEnabled(true),
          sample.schedules.first,
        ],
        records: [],
      );
      expect(reversed.nextSchedule!.id, 'tue-thu');
      expect(reversed.setEnabled('tue-thu', false).nextSchedule!.id, 'sat');
      expect(
        const CallRecord(
          id: 'processing',
          date: '오늘',
          status: CallStatus.completed,
          summaryStatus: CallSummaryStatus.processing,
        ).summaryLabel,
        '통화 요약을 준비하고 있어요.',
      );
      expect(
        const CallRecord(
          id: 'failed',
          date: '오늘',
          status: CallStatus.completed,
          summaryStatus: CallSummaryStatus.failed,
        ).summaryLabel,
        '통화 요약을 불러오지 못했어요.',
      );
    },
  );
}
