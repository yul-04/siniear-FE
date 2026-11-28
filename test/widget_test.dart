import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/dev/previews/core_controls_preview.dart';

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
  });

  void size(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('Preview validates, submits and resets form input', (
    tester,
  ) async {
    size(tester, const Size(400, 1040));
    await tester.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        home: const CoreControlsPreviewPage(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '확인'));
    await tester.pumpAndSettle();
    expect(find.text('모임 이름을 입력해 주세요.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, '아침 산책');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.ensureVisible(find.widgetWithText(FilledButton, '확인'));
    await tester.tap(find.widgetWithText(FilledButton, '확인'));
    await tester.pumpAndSettle();
    expect(find.text('입력한 내용을 확인했어요.'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, '다시 입력하기'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<EditableText>(find.byType(EditableText).first)
          .controller
          .text,
      isEmpty,
    );
    expect(find.text('모임 이름을 입력해 주세요.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Each navigation destination updates selection', (tester) async {
    size(tester, const Size(400, 1040));
    await tester.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        home: const CoreControlsPreviewPage(),
      ),
    );
    await tester.pumpAndSettle();
    for (final destination in SiniearProfileDestination.values) {
      await tester.tap(find.text(destination.label));
      await tester.pumpAndSettle();
      final nav = tester.widget<SiniearProfileNavigation>(
        find.byType(SiniearProfileNavigation),
      );
      expect(nav.selected, destination);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Disabled and loading buttons prevent duplicate actions', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        home: Scaffold(
          body: Column(
            children: [
              const SiniearButton(label: '비활성', onPressed: null),
              SiniearButton(
                label: '저장',
                isLoading: true,
                onPressed: () => calls++,
              ),
              SiniearButton(label: '확인', onPressed: () => calls++),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('비활성'));
    await tester.tap(find.byType(CircularProgressIndicator));
    expect(calls, 0);
    await tester.tap(find.text('확인'));
    expect(calls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Preview renders with original fonts and icons', (tester) async {
    size(tester, const Size(400, 1040));
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: SiniearTheme.light,
          home: const CoreControlsPreviewPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(SiniearProfileNavigation)).height, 88);
    expect(tester.takeException(), isNull);
    if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory('build').create(recursive: true);
        await File(
          'build/design_system_preview.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });

  testWidgets('Narrow screen and enlarged text remain usable', (tester) async {
    size(tester, const Size(320, 800));
    await tester.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: const CoreControlsPreviewPage(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('모임'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SiniearProfileNavigation>(
            find.byType(SiniearProfileNavigation),
          )
          .selected,
      SiniearProfileDestination.meetings,
    );
    await tester.drag(find.byType(ListView), const Offset(0, -1200));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
