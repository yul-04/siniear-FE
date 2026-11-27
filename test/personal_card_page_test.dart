import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/features/profile/personal_card_page.dart';
import 'package:siniear_fe/features/profile/personal_card_repository.dart';
import 'package:siniear_fe/features/profile/profile_repository.dart';
import 'package:siniear_fe/features/profile/profile_page.dart';
import 'package:siniear_fe/features/profile/manual_profile_page.dart';
import 'package:siniear_fe/features/home/member_home_page.dart';
import 'package:siniear_fe/main.dart';

ProfileData fixture() => ProfileData({
  ...ProfileData.sample.values,
  'nickname': '햇살산책',
  'card_name_mode': 'nickname',
  'intro': '고치는 손길로\n이웃을 잇는 사람',
  'age_band': '60대',
  'job_title': '설비 관리',
  'interests': ['목공', '스마트폰 사진'],
  'activity_goals': ['생활용품 만들기', '이웃과 배움 나누기'],
});

class Cards extends LocalPersonalCardRepository {
  Cards(super.profiles);
  bool conflict = false;
  int saves = 0;
  @override
  Future<PersonalCard> save(
    PersonalCard? original,
    PersonalCardSettings settings,
  ) {
    saves++;
    if (conflict) throw const ApiException('conflict', status: 409);
    return super.save(original, settings);
  }
}

void screen(WidgetTester t, [Size size = const Size(400, 1240)]) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.view.padding = const FakeViewPadding(top: 32);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetPadding);
}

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

Future<void> capture(WidgetTester t, GlobalKey key, String name) async {
  if (!const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) return;
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await b.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('build/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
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
      ('NanumGothic', ['NanumGothic-Regular.ttf']),
    ]) {
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(rootBundle.load('assets/fonts/$f'));
      }
      await loader.load();
    }
  });
  for (final style in SiniearPersonalCardStyle.values) {
    testWidgets(
      'N03 ${style.name} matches Figma geometry and shares front/back styling',
      (t) async {
        screen(t);
        final profiles = LocalProfileRepository(initial: fixture());
        final key = GlobalKey();
        await t.pumpWidget(
          MaterialApp(
            theme: SiniearTheme.light,
            home: RepaintBoundary(
              key: key,
              child: PersonalCardPage(
                profiles: profiles,
                cards: Cards(profiles),
                initialStyle: style,
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        await t.runAsync(
          () => precacheImage(
            const AssetImage('assets/cards/card-avatar.png'),
            t.element(find.byType(PersonalCardPage)),
          ),
        );
        await t.pumpAndSettle();
        final front = find.byType(SiniearPersonalCardFront),
            back = find.byType(SiniearPersonalCardBack);
        expect(t.getTopLeft(front), const Offset(24, 472));
        expect(t.getTopLeft(back), const Offset(24, 728));
        expect(t.getSize(front), const Size(352, 200));
        expect(t.widget<SiniearPersonalCardFront>(front).style, style);
        expect(t.widget<SiniearPersonalCardBack>(back).style, style);
        expect(
          t.getTopLeft(find.widgetWithText(FilledButton, '명함 저장하기')).dy,
          1168,
        );
        expect(t.takeException(), isNull);
        await capture(t, key, 'n03_${style.name}_preview');
      },
    );
  }
  testWidgets(
    'Home card opens editor, saved palette survives reopen and updates home',
    (t) async {
      screen(t);
      final profiles = LocalProfileRepository(initial: fixture());
      final cards = Cards(profiles);
      await t.pumpWidget(
        SiniearApp(
          showMemberHome: true,
          profileRepository: profiles,
          cardRepository: cards,
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byType(SiniearPersonalCardFront));
      await t.pumpAndSettle();
      await t.tap(find.text('그라데이션형'));
      await t.pumpAndSettle();
      await t.tap(find.bySemanticsLabel('빨강'));
      await t.pumpAndSettle();
      await t.tap(find.text('명함 저장하기'));
      await t.pumpAndSettle();
      expect(cards.saves, 1);
      await t.tap(find.text('‹  내 프로필로 돌아가기'));
      await t.pumpAndSettle();
      expect(find.byType(MemberHomePage), findsOneWidget);
      final home = t.widget<SiniearPersonalCardFront>(
        find.byType(SiniearPersonalCardFront),
      );
      expect(home.style, SiniearPersonalCardStyle.gradient);
      expect(home.cardColor, SiniearCardColor.red);
      await t.tap(find.text('나의 소개'));
      await t.pumpAndSettle();
      expect(find.byType(ProfilePage), findsOneWidget);
      await see(t, find.text('나의 두 번째 명함'));
      await t.tap(find.text('나의 두 번째 명함'));
      await t.pumpAndSettle();
      expect(
        t
            .widget<SiniearPersonalCardBack>(
              find.byType(SiniearPersonalCardBack),
            )
            .style,
        SiniearPersonalCardStyle.gradient,
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Conflict preserves design and dirty exit requires confirmation',
    (t) async {
      screen(t);
      final profiles = LocalProfileRepository(initial: fixture());
      final cards = Cards(profiles)..conflict = true;
      await t.pumpWidget(
        SiniearApp(
          showMemberHome: true,
          profileRepository: profiles,
          cardRepository: cards,
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byType(SiniearPersonalCardFront));
      await t.pumpAndSettle();
      await t.tap(find.text('패턴형'));
      await t.pumpAndSettle();
      await t.tap(find.text('명함 저장하기'));
      await t.pumpAndSettle();
      expect(cards.saves, 1);
      expect(
        t
            .widget<SiniearPersonalCardFront>(
              find.byType(SiniearPersonalCardFront),
            )
            .style,
        SiniearPersonalCardStyle.pattern,
      );
      expect(
        t
            .widget<FilledButton>(find.widgetWithText(FilledButton, '명함 저장하기'))
            .onPressed,
        isNull,
      );
      await t.tap(find.text('‹  내 프로필로 돌아가기'));
      await t.pumpAndSettle();
      expect(find.text('저장하지 않은 디자인 변경은 사라져요.'), findsOneWidget);
      await t.tap(find.text('계속 편집'));
      await t.pumpAndSettle();
      expect(find.byType(PersonalCardPage), findsOneWidget);
      expect(await cards.load(), isNull);
    },
  );
  testWidgets(
    'Information edits retain selected style and controls scroll at 320px and 2x',
    (t) async {
      screen(t, const Size(320, 700));
      final profiles = LocalProfileRepository(initial: fixture());
      final cards = Cards(profiles);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: PersonalCardPage(profiles: profiles, cards: cards),
        ),
      );
      await t.pumpAndSettle();
      await see(t, find.text('패턴형'));
      await t.tap(find.text('패턴형'));
      await t.pumpAndSettle();
      await see(t, find.text('정보 수정'));
      await t.tap(find.text('정보 수정'));
      await t.pumpAndSettle();
      expect(find.byType(ManualProfilePage), findsOneWidget);
      await t.tap(find.text('‹  내 프로필로 돌아가기'));
      await t.pumpAndSettle();
      await see(t, find.byType(SiniearPersonalCardFront), -220);
      expect(
        t
            .widget<SiniearPersonalCardFront>(
              find.byType(SiniearPersonalCardFront),
            )
            .style,
        SiniearPersonalCardStyle.pattern,
      );
      await t.tap(find.text('명함 저장하기'));
      await t.pumpAndSettle();
      expect(
        (await cards.load())!.settings.style,
        SiniearPersonalCardStyle.pattern,
      );
      expect(t.takeException(), isNull);
    },
  );
}
