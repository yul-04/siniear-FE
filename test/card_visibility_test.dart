import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/features/profile/card_visibility_page.dart';
import 'package:siniear_fe/features/profile/personal_card_page.dart';
import 'package:siniear_fe/features/profile/personal_card_repository.dart';
import 'package:siniear_fe/features/profile/profile_repository.dart';

ProfileData profile() => ProfileData({
  ...ProfileData.sample.values,
  'nickname': '햇살산책',
  'card_name_mode': 'nickname',
  'intro': '함께 걸어요',
  'job_title': '설비 관리',
  'age_band': '60대',
  'experience': '비공개 약력',
  'activity_goals': ['이웃과 만들고 배우기'],
  'interests': ['목공', '스마트폰 사진'],
  'strengths': ['꼼꼼함'],
});

class Cards extends LocalPersonalCardRepository {
  Cards(super.profiles);
  bool conflict = false;
  final writes = <PersonalCardSettings>[];
  @override
  Future<PersonalCard> save(
    PersonalCard? original,
    PersonalCardSettings settings,
  ) {
    writes.add(settings);
    if (conflict) throw const ApiException('충돌', status: 409);
    return super.save(original, settings);
  }
}

void screen(WidgetTester t, [Size size = const Size(400, 1088)]) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.view.padding = const FakeViewPadding(top: 32);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetPadding);
}

Finder slot(String key) => find.byKey(ValueKey('visibility-$key'));
Finder toggle(String key) => find.descendant(
  of: slot(key),
  matching: find.byType(SiniearVisibilityToggle),
);
Future<void> see(WidgetTester t, Finder f, [double delta = 220]) async {
  await t.scrollUntilVisible(
    f,
    delta,
    scrollable: find.byType(Scrollable).first,
  );
  await t.pumpAndSettle();
  await t.ensureVisible(f);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('Noto Sans KR');
    for (final w in ['Regular', 'Medium', 'Bold']) {
      loader.addFont(rootBundle.load('assets/fonts/NotoSansKR-$w.otf'));
    }
    await loader.load();
  });
  testWidgets(
    'N05 matches Figma seven rows, default states, notice and fixed save button',
    (t) async {
      screen(t);
      final profiles = LocalProfileRepository(initial: profile());
      final key = GlobalKey();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: RepaintBoundary(
            key: key,
            child: CardVisibilityPage(
              profile: profile(),
              original: null,
              draft: const PersonalCardSettings(),
              profiles: profiles,
              cards: Cards(profiles),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.getTopLeft(slot('intro')), const Offset(24, 152));
      expect(t.getSize(slot('intro')), const Size(352, 88));
      expect(t.getTopLeft(slot('avatar_key')).dy, 776);
      expect(t.getSize(toggle('intro')), const Size(96, 56));
      expect(
        t.widget<SiniearVisibilityToggle>(toggle('experience')).isPublic,
        isFalse,
      );
      expect(find.byType(SiniearVisibilityToggle), findsNWidgets(7));
      expect(find.byType(SvgPicture), findsNothing);
      expect(
        t.getTopLeft(find.widgetWithText(FilledButton, '공개 설정 저장')).dy,
        1016,
      );
      expect(t.takeException(), isNull);
      if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
        await t.runAsync(() async {
          final b =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await b.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'build/n05_preview.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    },
  );
  testWidgets(
    'Visibility saves independently from N03 design draft and hides job and avatar',
    (t) async {
      screen(t, const Size(400, 1240));
      final profiles = LocalProfileRepository(initial: profile());
      final cards = Cards(profiles);
      await cards.save(null, const PersonalCardSettings());
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: PersonalCardPage(profiles: profiles, cards: cards),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('그라데이션형'));
      await t.pumpAndSettle();
      await t.tap(find.bySemanticsLabel('빨강'));
      await t.pumpAndSettle();
      await t.tap(find.text('공개 설정'));
      await t.pumpAndSettle();
      await t.tap(toggle('job_title'));
      await t.pumpAndSettle();
      await t.tap(toggle('avatar_key'));
      await t.pumpAndSettle();
      await t.tap(find.text('공개 설정 저장'));
      await t.pumpAndSettle();
      final saved = (await cards.load())!;
      expect(saved.settings.style, SiniearPersonalCardStyle.basic);
      expect(saved.settings.color, SiniearCardColor.green);
      expect(saved.settings.visibleFields, isNot(contains('job_title')));
      expect(saved.settings.visibleFields, isNot(contains('avatar_key')));
      expect(saved.settings.visibleFields, isNot(contains('photo_url')));
      final front = t.widget<SiniearPersonalCardFront>(
        find.byType(SiniearPersonalCardFront),
      );
      expect(front.style, SiniearPersonalCardStyle.gradient);
      expect(front.cardColor, SiniearCardColor.red);
      expect(front.job, isEmpty);
      expect(front.showAvatar, isFalse);
      await t.tap(find.text('명함 저장하기'));
      await t.pumpAndSettle();
      expect(
        (await cards.load())!.settings.style,
        SiniearPersonalCardStyle.gradient,
      );
      expect(
        (await cards.load())!.settings.visibleFields,
        isNot(contains('job_title')),
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Unsaved changes are discarded only after confirmation; first visibility save creates card',
    (t) async {
      screen(t, const Size(400, 1240));
      final profiles = LocalProfileRepository(initial: profile());
      final cards = Cards(profiles);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: PersonalCardPage(profiles: profiles, cards: cards),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('공개 설정'));
      await t.pumpAndSettle();
      await t.tap(toggle('interests'));
      await t.pumpAndSettle();
      await t.tap(find.text('‹  개인 명함으로 돌아가기'));
      await t.pumpAndSettle();
      expect(find.text('저장하지 않은 공개 설정은 사라져요.'), findsOneWidget);
      await t.tap(find.text('계속 설정'));
      await t.pumpAndSettle();
      expect(
        t.widget<SiniearVisibilityToggle>(toggle('interests')).isPublic,
        isFalse,
      );
      await t.tap(find.text('‹  개인 명함으로 돌아가기'));
      await t.pumpAndSettle();
      await t.tap(find.text('나가기'));
      await t.pumpAndSettle();
      expect(cards.writes, isEmpty);
      await t.tap(find.text('공개 설정'));
      await t.pumpAndSettle();
      expect(
        t.widget<SiniearVisibilityToggle>(toggle('interests')).isPublic,
        isTrue,
      );
      await t.tap(toggle('interests'));
      await t.pumpAndSettle();
      await t.tap(find.text('공개 설정 저장'));
      await t.pumpAndSettle();
      expect(cards.writes, hasLength(1));
      expect(
        (await cards.load())!.settings.visibleFields,
        isNot(contains('interests')),
      );
    },
  );
  testWidgets(
    '409 keeps selection, blocks replay and reload requires confirmation',
    (t) async {
      screen(t);
      final profiles = LocalProfileRepository(initial: profile());
      final cards = Cards(profiles)..conflict = true;
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: CardVisibilityPage(
            profile: profile(),
            original: null,
            draft: const PersonalCardSettings(),
            cards: cards,
            profiles: profiles,
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(toggle('job_title'));
      await t.pumpAndSettle();
      await t.tap(find.text('공개 설정 저장'));
      await t.pumpAndSettle();
      expect(cards.writes, hasLength(1));
      expect(
        t.widget<SiniearVisibilityToggle>(toggle('job_title')).isPublic,
        isFalse,
      );
      expect(
        t
            .widget<FilledButton>(find.widgetWithText(FilledButton, '공개 설정 저장'))
            .onPressed,
        isNull,
      );
      await see(t, find.text('최신 명함 불러오기'));
      await t.tap(find.text('최신 명함 불러오기'));
      await t.pumpAndSettle();
      expect(find.text('현재 선택 대신 서버의 공개 설정을 표시해요.'), findsOneWidget);
      await t.tap(find.text('계속 설정'));
      await t.pumpAndSettle();
      await see(t, slot('job_title'), -220);
      expect(
        t.widget<SiniearVisibilityToggle>(toggle('job_title')).isPublic,
        isFalse,
      );
    },
  );
  testWidgets('N05 preserves unlisted fields and supports 320px with 2x text', (
    t,
  ) async {
    screen(t, const Size(320, 640));
    final profiles = LocalProfileRepository(initial: profile());
    final cards = Cards(profiles);
    final original = await cards.save(
      null,
      const PersonalCardSettings(
        visibleFields: ['strengths', 'region_code', 'avatar_key', 'photo_url'],
      ),
    );
    await t.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<PersonalCard>(
                  builder: (_) => CardVisibilityPage(
                    profile: profile(),
                    original: original,
                    draft: original.settings,
                    cards: cards,
                    profiles: profiles,
                  ),
                ),
              ),
              child: const Text('설정 열기'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('설정 열기'));
    await t.pumpAndSettle();
    await see(t, slot('avatar_key'));
    await t.tap(toggle('avatar_key'));
    await t.pumpAndSettle();
    await t.tap(find.text('공개 설정 저장'));
    await t.pumpAndSettle();
    expect((await cards.load())!.settings.visibleFields, [
      'strengths',
      'region_code',
    ]);
    expect(t.takeException(), isNull);
  });
}
