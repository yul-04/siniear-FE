import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/auth/login_page.dart';

void main() {
  setUpAll(() async {
    final loader = FontLoader('Noto Sans KR');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      loader.addFont(rootBundle.load('assets/fonts/NotoSansKR-$weight.otf'));
    }
    await loader.load();
  });
  void screen(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = const FakeViewPadding(top: 32);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetPadding);
  }

  testWidgets('L02 matches Figma layout and exported asset geometry', (
    tester,
  ) async {
    screen(tester, const Size(400, 1040));
    final key = GlobalKey();
    var logins = 0;
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: SiniearTheme.light,
          debugShowCheckedModeBanner: false,
          home: LoginPage(onLogin: () => logins++),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('신이어 · 우리 동네 이웃과 함께')).dy, 48);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('login-introduction'))).dy,
      152,
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('login-introduction'))),
      const Size(352, 112),
    );
    expect(tester.getTopLeft(find.byKey(const ValueKey('login-logo'))).dy, 288);
    expect(
      tester.getSize(find.byKey(const ValueKey('login-logo'))),
      const Size(352, 198),
    );
    expect(tester.getTopLeft(find.byType(FilledButton)).dy, 550);
    expect(tester.getSize(find.byType(FilledButton)), const Size(352, 56));
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('login-first-use'))).dy,
      630,
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('login-first-use'))),
      const Size(352, 128),
    );
    final icons = find.byType(SvgPicture);
    expect(icons, findsNWidgets(2));
    expect(tester.getSize(icons.first).width, closeTo(318.297, 0.001));
    expect(tester.getSize(icons.first).height, closeTo(173.154, 0.001));
    expect(tester.getSize(icons.last), const Size(20, 20));
    await tester.tap(find.text('카카오 로그인'));
    expect(logins, 1);
    expect(tester.takeException(), isNull);
    if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          'build/l02_preview.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });
  testWidgets(
    'L02 stays scrollable at narrow width with enlarged text and exposes errors',
    (tester) async {
      screen(tester, const Size(320, 600));
      await tester.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          debugShowCheckedModeBanner: false,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: LoginPage(onLogin: () {}, error: '연결을 확인해 주세요.'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('카카오 로그인'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('카카오 로그인').hitTestable(), findsOneWidget);
      await tester.ensureVisible(find.text('연결을 확인해 주세요.'));
      await tester.pumpAndSettle();
      expect(find.text('연결을 확인해 주세요.').hitTestable(), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('처음 이용하시나요?'),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('L02 loading disables duplicate login actions', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        debugShowCheckedModeBanner: false,
        home: LoginPage(onLogin: () => calls++, isLoading: true),
      ),
    );
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(calls, 0);
  });
}
