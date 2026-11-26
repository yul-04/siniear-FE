import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/features/home/first_visit_home_page.dart';
import 'package:siniear_fe/features/meetings/my_meetings_page.dart';
import 'package:siniear_fe/main.dart';

void main() {
  setUpAll(() async {
    final fonts = FontLoader('Noto Sans KR');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/NotoSansKR-$weight.otf'));
    }
    await fonts.load();
  });
  void screen(WidgetTester tester, [Size size = const Size(400, 1040)]) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = const FakeViewPadding(top: 32);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetPadding);
  }

  testWidgets('N00-A matches Figma and reuses all five 24px SVG icons', (
    tester,
  ) async {
    screen(tester);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: SiniearTheme.light,
          home: const FirstVisitHomePage(nickname: '홍길동', region: '서울 동작구'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('홍길동님, 반가워요')).dy, 48);
    expect(tester.getTopLeft(find.byTooltip('설정')), const Offset(328, 72));
    expect(
      tester
          .getTopLeft(find.byKey(const ValueKey('first-visit-profile-guide')))
          .dy,
      152,
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('first-visit-profile-guide'))),
      const Size(352, 344),
    );
    expect(
      tester.getTopLeft(find.widgetWithText(FilledButton, 'AI와 이야기하며 만들기')).dy,
      352,
    );
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('first-visit-meetings'))).dy,
      520,
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('first-visit-meetings'))),
      const Size(352, 176),
    );
    expect(tester.getTopLeft(find.byType(SiniearProfileNavigation)).dy, 952);
    expect(find.byType(SvgPicture), findsNWidgets(5));
    for (final element in find.byType(SvgPicture).evaluate()) {
      expect(tester.getSize(find.byWidget(element.widget)), const Size(24, 24));
    }
    expect(tester.takeException(), isNull);
    if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
      await tester.runAsync(() async {
        final b =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await b.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          'build/n00a_preview.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });
  testWidgets(
    'First-visit home uses supplied identity and both meeting actions reach M01',
    (tester) async {
      screen(tester);
      await tester.pumpWidget(
        const SiniearApp(
          showFirstVisitHome: true,
          nickname: '김신이어',
          initialRegion: '서울 종로구',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('김신이어님, 반가워요'), findsOneWidget);
      expect(find.text('서울 종로구의 이웃을 만나보세요'), findsOneWidget);
      for (final label in ['모임 둘러보기', '모임']) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(find.byType(MyMeetingsPage), findsOneWidget);
        expect(find.text('내 모임 및 일정'), findsOneWidget);
        await tester.tap(find.text('홈'));
        await tester.pumpAndSettle();
        expect(find.byType(FirstVisitHomePage), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Profile actions give explicit pending guidance and keep home selected',
    (tester) async {
      screen(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: const FirstVisitHomePage(nickname: '이웃친구', region: '서울 동작구'),
        ),
      );
      await tester.tap(find.text('AI와 이야기하며 만들기'));
      await tester.pumpAndSettle();
      expect(find.text('AI 프로필 작성 화면을 준비하고 있어요.'), findsOneWidget);
      await tester.tap(find.text('직접 작성하기'));
      await tester.pumpAndSettle();
      expect(find.text('프로필 직접 작성 화면을 준비하고 있어요.'), findsOneWidget);
      expect(
        tester
            .widget<SiniearProfileNavigation>(
              find.byType(SiniearProfileNavigation),
            )
            .selected,
        SiniearProfileDestination.home,
      );
    },
  );
  testWidgets('N00-A grows and scrolls at 320px and 2x text', (tester) async {
    screen(tester, const Size(320, 600));
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: FirstVisitHomePage(
          nickname: '신이어친구',
          region: '서울 동작구',
          onMeetings: () => calls++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('모임 둘러보기'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('모임 둘러보기').hitTestable(), findsOneWidget);
    await tester.tap(find.text('모임 둘러보기'));
    expect(calls, 1);
    expect(tester.takeException(), isNull);
  });
}
