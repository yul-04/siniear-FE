import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/dev/previews/encouragement_preview.dart';
import 'package:siniear_fe/features/meetings/encouragement_inbox.dart';

class MutableInbox extends PreviewEncouragementInboxRepository {
  final calls = <String?>[];
  bool tagOnly = false, invalidCursor = false;
  @override
  Future<EncouragementInboxData> load(String groupId, {String? cursor}) async {
    calls.add(cursor);
    if (cursor != null && invalidCursor) {
      throw const ApiException('잘못된 커서', code: 'INVALID_CURSOR');
    }
    final source = await super.load(groupId, cursor: cursor);
    return EncouragementInboxData({
      'items': [
        for (final item in source.items) {...item, if (tagOnly) 'text': null},
      ],
      'tag_counts': [
        for (final count in source.counts.entries)
          {'tag': count.key, 'count': count.value},
      ],
      'next_cursor': invalidCursor ? 'next' : null,
    });
  }
}

void main() {
  setUpAll(() async {
    for (final (family, files) in [
      (
        'Noto Sans KR',
        [
          'NotoSansKR-Regular.otf',
          'NotoSansKR-Medium.otf',
          'NotoSansKR-Bold.otf',
        ],
      ),
      (
        'IBM Plex Sans KR',
        ['IBMPlexSansKR-Light.ttf', 'IBMPlexSansKR-Regular.ttf'],
      ),
    ]) {
      final loader = FontLoader(family);
      for (final file in files) {
        loader.addFont(rootBundle.load('assets/fonts/$file'));
      }
      await loader.load();
    }
  });

  void screen(WidgetTester t) {
    t.view.physicalSize = const Size(400, 1336);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 32);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPadding);
  }

  testWidgets(
    'R05 matches the Figma card, tag table, message cards and fixed return action',
    (t) async {
      screen(t);
      final boundary = GlobalKey();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: RepaintBoundary(
            key: boundary,
            child: encouragementInboxPreview(),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.runAsync(
        () => precacheImage(
          const AssetImage('assets/cards/card-avatar.png'),
          t.element(find.byType(EncouragementInboxPage)),
        ),
      );
      await t.pumpAndSettle();
      expect(t.getTopLeft(find.text('내 명함의 응원')), const Offset(24, 80));
      expect(
        t.getTopLeft(find.byType(SiniearGroupCard)),
        const Offset(24, 152),
      );
      expect(t.getSize(find.byType(SiniearGroupCard)), const Size(352, 200));
      expect(t.getTopLeft(find.text('받은 응원 태그')), const Offset(40, 392));
      expect(find.text('이 동호회에서 받은 태그 9개'), findsOneWidget);
      expect(find.text('3개'), findsOneWidget);
      expect(find.text('0개'), findsNothing);
      expect(find.text('2026년 11월 28일'), findsOneWidget);
      expect(find.text('2026년 11월 21일'), findsOneWidget);
      expect(
        find.text('박정희'),
        findsNothing,
      ); // Not part of the supplied API response.
      expect(
        t.getSize(find.widgetWithText(OutlinedButton, '내 동호회 명함으로')),
        const Size(352, 56),
      );
      if (const bool.fromEnvironment('R05_CAPTURE')) {
        await t.runAsync(() async {
          final render =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final picture = await render.toImage();
          final bytes = await picture.toByteData(
            format: ui.ImageByteFormat.png,
          );
          await File('build/r05.png').writeAsBytes(bytes!.buffer.asUint8List());
          picture.dispose();
        });
      }
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Tag-only reviews count towards totals without rendering an empty message card',
    (t) async {
      screen(t);
      final repo = MutableInbox()..tagOnly = true;
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: EncouragementInboxPage(
            repository: repo,
            groupId: 'walking',
            card: encouragementInboxPreview().card,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('이 동호회에서 받은 태그 9개'), findsOneWidget);
      expect(find.text('아직 받은 응원 문구가 없어요.'), findsOneWidget);
      expect(find.text('아직 받은 응원이 없어요'), findsNothing);
      expect(find.text('2026년 11월 28일'), findsNothing);
    },
  );

  testWidgets(
    'Invalid cursor retries the first page and pull-to-refresh also refreshes the card',
    (t) async {
      screen(t);
      final repo = MutableInbox()..invalidCursor = true;
      var cardReads = 0;
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: EncouragementInboxPage(
            repository: repo,
            groupId: 'walking',
            card: encouragementInboxPreview().card,
            refreshCard: () async {
              cardReads++;
              return encouragementInboxPreview().card;
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(cardReads, 1);
      await t.ensureVisible(find.text('더 보기'));
      await t.pumpAndSettle();
      await t.tap(find.text('더 보기'));
      await t.pumpAndSettle();
      expect(repo.calls, [null, 'next']);
      expect(find.text('잘못된 커서'), findsOneWidget);
      repo.invalidCursor = false;
      await t.ensureVisible(find.text('다시 불러오기'));
      await t.pumpAndSettle();
      await t.tap(find.text('다시 불러오기'));
      await t.pumpAndSettle();
      expect(repo.calls.last, isNull);
      expect(cardReads, 2);
      final refresh = t
          .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
          .show();
      await t.pumpAndSettle();
      await refresh;
      expect(cardReads, 3);
      expect(repo.calls.last, isNull);
      expect(find.text('이 동호회에서 받은 태그 9개'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
