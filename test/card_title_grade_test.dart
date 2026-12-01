import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/features/card_book/card_book_repository.dart';
import 'package:siniear_fe/features/card_book/received_card_view.dart';
import 'package:siniear_fe/features/profile/new_title_dialog.dart';

void main() {
  setUpAll(() async {
    final loader = FontLoader('IBM Plex Sans KR');
    for (final weight in ['Light', 'Regular']) {
      loader.addFont(rootBundle.load('assets/fonts/IBMPlexSansKR-$weight.ttf'));
    }
    await loader.load();
  });
  void screen(WidgetTester t, [Size size = const Size(400, 720)]) {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
  }

  Finder icon(SiniearRedesignIcon value) =>
      find.byWidgetPredicate((w) => w is SiniearRedesignSvg && w.icon == value);

  for (final (tier, label, marker) in [
    ('silver', '실버', SiniearRedesignIcon.titleSilver),
    ('gold', '골드', SiniearRedesignIcon.titleGold),
    ('diamond', '다이아', SiniearRedesignIcon.titleDiamond),
  ]) {
    testWidgets(
      'Editor option and award popup show $tier marker between title and grade',
      (t) async {
        screen(t);
        await t.pumpWidget(
          MaterialApp(
            theme: SiniearTheme.light,
            home: Scaffold(
              body: SiniearActivityTitleOption(
                label: '프로참석러',
                tier: tier,
                selected: true,
                onPressed: () {},
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('프로참석러'), findsOneWidget);
        expect(find.text(label), findsOneWidget);
        expect(
          t.getTopLeft(icon(marker)).dx,
          greaterThan(t.getTopRight(find.text('프로참석러')).dx),
        );
        expect(
          t.getTopLeft(find.text(label)).dx,
          greaterThan(t.getTopRight(icon(marker)).dx),
        );
        await t.pumpWidget(
          MaterialApp(
            theme: SiniearTheme.light,
            home: NewTitleDialog(
              groupName: '걷기 동호회',
              title: '프로참석러',
              tier: tier,
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(icon(marker), findsOneWidget);
        expect(find.text(label), findsOneWidget);
        expect(find.textContaining('|'), findsNothing);
        expect(t.takeException(), isNull);
      },
    );
  }

  for (final (screenName, tier, label, marker) in [
    ('N04', 'gold', '골드', SiniearRedesignIcon.titleGold),
    ('R05-B', 'silver', '실버', SiniearRedesignIcon.titleSilver),
    ('R07', 'diamond', '다이아', SiniearRedesignIcon.titleDiamond),
  ]) {
    testWidgets(
      '$screenName grade uses its 12px Figma icon, grey label and 8px gaps',
      (t) async {
        screen(t);
        await t.pumpWidget(
          MaterialApp(
            theme: SiniearTheme.light,
            home: Scaffold(
              body: Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: 352,
                  child: SiniearGroupCard(
                    group: '동작구 걷기 동호회',
                    displayName: '햇살산책',
                    membership: '가입 1년차 · 2026.11.01 가입',
                    activityTitle: '신규 회원',
                    activityTier: tier,
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        final title = find.text('신규 회원');
        final grade = find.text(label);
        expect(t.getSize(icon(marker)), const Size(12, 12));
        expect(t.getSize(find.byType(SiniearCardTitleBadge)).height, 24);
        expect(t.getTopLeft(find.byType(SiniearCardTitleBadge)).dy, 134);
        expect(
          t.getTopLeft(find.byType(SiniearCardTitleBadge)).dx -
              t.getTopLeft(find.byType(SiniearGroupCard)).dx,
          32,
        );
        expect(find.text('60대'), findsNothing);
        expect(
          t.getTopLeft(icon(marker)).dx - t.getTopRight(title).dx,
          closeTo(8, .01),
        );
        expect(
          t.getTopLeft(grade).dx - t.getTopRight(icon(marker)).dx,
          closeTo(8, .01),
        );
        expect(t.widget<Text>(grade).style!.color, SiniearColors.navInactive);
        expect(find.textContaining('|'), findsNothing);
        expect(
          File('assets/icons/redesign/${marker.asset}.svg').lengthSync(),
          greaterThan(0),
        );
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Received card uses public title_tier and never shows a grade for an absent public title',
    (t) async {
      screen(t);
      Map<String, dynamic> data({required bool title}) => {
        'id': 'received',
        'kind': 'group',
        'name': '김영수',
        'template_key': 'default',
        'color_code': '#1D961B',
        'fields': {if (title) 'title': '신규 회원', 'title_tier': 'diamond'},
        'group': {
          'id': 'walking',
          'name': '동작구 걷기 동호회',
          'joined_at': '2026-11-01T00:00:00+09:00',
          'badge_url': null,
        },
      };
      final book = LocalCardBookRepository();
      Widget app(bool title) => MaterialApp(
        theme: SiniearTheme.light,
        home: Scaffold(
          body: SizedBox(
            width: 352,
            child: ReceivedCardView(
              card: ReceivedCard(data(title: title)),
              repository: book,
            ),
          ),
        ),
      );
      await t.pumpWidget(app(true));
      await t.pumpAndSettle();
      expect(find.text('신규 회원'), findsOneWidget);
      expect(find.text('다이아'), findsOneWidget);
      expect(icon(SiniearRedesignIcon.titleDiamond), findsOneWidget);
      await t.pumpWidget(app(false));
      await t.pumpAndSettle();
      expect(find.text('회원'), findsOneWidget);
      expect(find.text('다이아'), findsNothing);
      expect(icon(SiniearRedesignIcon.titleDiamond), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Long titles on a narrow card keep the grade readable without overflow',
    (t) async {
      screen(t, const Size(320, 700));
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: const [
                  SiniearGroupCard(
                    group: '동호회',
                    displayName: '회원',
                    membership: '가입 1년차',
                    activityTitle: '함께 걷는 번개모임마스터',
                    activityTier: 'diamond',
                  ),
                  SiniearGroupCard(
                    group: '동호회',
                    displayName: '회원',
                    membership: '가입 1년차',
                    activityTitle: '칭호만 있어요',
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('다이아'), findsOneWidget);
      expect(find.text('칭호만 있어요'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  if (const bool.fromEnvironment('CARD_GRADE_CAPTURE')) {
    testWidgets('Render the three requested grade references', (t) async {
      screen(t);
      final key = GlobalKey();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: RepaintBoundary(
            key: key,
            child: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    for (final (title, tier, name, group) in [
                      ('창립 멤버', 'gold', '햇살산책', '우리동네 공작소'),
                      ('신규 회원', 'silver', '햇살산책', '동작구 걷기 동호회'),
                      ('신규 회원', 'diamond', '김영수', '동작구 걷기 동호회'),
                    ]) ...[
                      SiniearGroupCard(
                        group: group,
                        displayName: name,
                        membership: '가입 1년차 · 2026.11.01 가입',
                        activityTitle: title,
                        activityTier: tier,
                      ),
                      const SizedBox(height: 16),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        try {
          final data = (await image.toByteData(
            format: ui.ImageByteFormat.png,
          ))!;
          await File(
            'build/card-grade-review.png',
          ).writeAsBytes(data.buffer.asUint8List());
        } finally {
          image.dispose();
        }
      });
    });
  }
}
