import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/profile/group_card_page.dart';
import 'package:siniear_fe/features/profile/group_card_repository.dart';
import 'package:siniear_fe/features/profile/new_title_dialog.dart';

void screen(WidgetTester t, [Size size = const Size(400, 800)]) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
}

void main() {
  setUpAll(() async {
    final font = FontLoader('Noto Sans KR');
    for (final w in ['Regular', 'Medium']) {
      font.addFont(rootBundle.load('assets/fonts/NotoSansKR-$w.otf'));
    }
    await font.load();
  });
  testWidgets(
    'O01 matches Figma geometry and later returns without changing the page',
    (t) async {
      screen(t);
      final key = GlobalKey();
      NewTitleAction? action;
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          debugShowCheckedModeBanner: false,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    action = await showDialog<NewTitleAction>(
                      context: context,
                      barrierDismissible: false,
                      builder: (_) => RepaintBoundary(
                        key: key,
                        child: const NewTitleDialog(
                          groupName: '동작구 걷기 동호회',
                          title: '프로참석러',
                        ),
                      ),
                    );
                  },
                  child: const Text('열기'),
                ),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('열기'));
      await t.pumpAndSettle();
      final dialog = find
          .descendant(of: find.byType(Dialog), matching: find.byType(Material))
          .first;
      expect(t.getSize(dialog), const Size(352, 480));
      expect(
        t.getSize(find.byKey(const ValueKey('new-title-award'))),
        const Size(304, 112),
      );
      expect(
        t.getSize(find.widgetWithText(FilledButton, '받은 칭호 보기')),
        const Size(304, 56),
      );
      expect(
        t.getSize(find.widgetWithText(OutlinedButton, '나중에')),
        const Size(304, 56),
      );
      if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
        await t.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'build/o01_preview.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      await t.tapAt(const Offset(5, 5));
      await t.pumpAndSettle();
      expect(find.byType(NewTitleDialog), findsOneWidget);
      await t.tap(find.text('나중에'));
      await t.pumpAndSettle();
      expect(action, NewTitleAction.later);
      expect(find.text('열기'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Received titles opens the matching membership list without selecting a title',
    (t) async {
      screen(t);
      final repo = LocalGroupCardRepository.preview();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: GroupCardPage(
            repository: repo,
            newTitleNotice: const NewTitleNotice(
              membershipId: 'membership-walking',
              titleId: 'regular-walking',
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(NewTitleDialog), findsOneWidget);
      expect(
        t.widget<NewTitleDialog>(find.byType(NewTitleDialog)).groupName,
        '동작구 걷기 동호회',
      );
      await t.tap(find.text('받은 칭호 보기'));
      await t.pumpAndSettle();
      expect(find.byType(NewTitleDialog), findsNothing);
      final panel = find.byKey(const ValueKey('group-card-titles'));
      expect(panel.hitTestable(), findsOneWidget);
      expect(
        find.descendant(of: panel, matching: find.text('프로참석러')),
        findsOneWidget,
      );
      expect((await repo.load()).last.selectedTitleId, 'founder-walking');
      await t.drag(find.byType(ListView).first, const Offset(0, 1200));
      await t.pumpAndSettle();
      await t.drag(find.byType(ListView).first, const Offset(0, 1200));
      await t.pumpAndSettle();
      expect(find.byType(NewTitleDialog), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'No popup is inferred from an existing titles list or a mismatched award',
    (t) async {
      screen(t);
      for (final notice in [
        null,
        const NewTitleNotice(
          membershipId: 'membership-walking',
          titleId: 'not-awarded',
        ),
        const NewTitleNotice(
          membershipId: 'another-membership',
          titleId: 'regular-walking',
        ),
      ]) {
        await t.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            theme: SiniearTheme.light,
            home: GroupCardPage(
              repository: LocalGroupCardRepository.preview(),
              newTitleNotice: notice,
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.byType(NewTitleDialog), findsNothing);
      }
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'O01 supports long names, narrow screen, large text and system back',
    (t) async {
      screen(t, const Size(320, 560));
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          builder: (_, child) => MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 560),
              textScaler: TextScaler.linear(2),
            ),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showNewTitleDialog(
                  context,
                  groupName: '함께 걷고 나누는 우리동네 동호회',
                  title: '번개모임마스터',
                ),
                child: const Text('열기'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('열기'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('나중에'),
        160,
        scrollable: find.descendant(
          of: find.byType(NewTitleDialog),
          matching: find.byType(Scrollable),
        ),
      );
      expect(find.text('나중에').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byType(NewTitleDialog), findsNothing);
    },
  );
}
