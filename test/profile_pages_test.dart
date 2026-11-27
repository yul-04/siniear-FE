import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/features/profile/profile_page.dart';
import 'package:siniear_fe/features/profile/manual_profile_page.dart';
import 'package:siniear_fe/features/profile/profile_repository.dart';
import 'package:siniear_fe/features/home/member_home_page.dart';
import 'package:siniear_fe/main.dart';

ProfileData fixture() => ProfileData({
  ...ProfileData.sample.values,
  'nickname': '햇살산책',
  'card_name_mode': 'nickname',
  'age_band': '60대',
  'job_title': '설비 관리',
  'intro': '30년간 설비를 돌보며 쌓은 경험을\n이웃과 나누고, 목공을 배우고 싶어요',
  'experience': '설비 관리 30년\n기계 점검과 수리',
  'interests': ['목공', '스마트폰 사진'],
  'activity_goals': ['작은 생활용품 만들기', '경험 나누기'],
});

class Profiles extends LocalProfileRepository {
  Profiles() : super(initial: fixture());
  bool fail = false, conflict = false;
  @override
  Future<ProfileData> load() {
    if (fail) throw const ApiException('프로필 조회 실패');
    return super.load();
  }

  @override
  Future<ProfileData> save(ProfileData original, ProfileDraft draft) {
    if (conflict) throw const ApiException('충돌', status: 409);
    return super.save(original, draft);
  }
}

void screen(WidgetTester t, Size size) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.view.padding = const FakeViewPadding(top: 32);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetPadding);
}

Finder field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is SiniearProfileField && w.label == label,
  ),
  matching: find.byType(TextFormField),
);
Future<void> capture(WidgetTester t, GlobalKey key, String name) async {
  if (!const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) return;
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await b.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('build/$name.png').writeAsBytes(data!.buffer.asUint8List());
    image.dispose();
  });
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
    'N01 matches Figma layout and reuses all source icons at original sizes',
    (t) async {
      screen(t, const Size(400, 1392));
      final key = GlobalKey();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: RepaintBoundary(
            key: key,
            child: ProfilePage(
              repository: Profiles(),
              groupCardHelp: '우리동네 공작소 (회원)',
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(
        t.getTopLeft(find.byKey(const ValueKey('profile-summary'))),
        const Offset(24, 152),
      );
      expect(
        t.getSize(find.byKey(const ValueKey('profile-summary'))),
        const Size(352, 272),
      );
      expect(t.getTopLeft(find.byType(SiniearAIProfileEntry)).dy, 448);
      expect(t.getTopLeft(find.text('나의 경험과 앞으로의 삶')).dy, 568);
      expect(t.getTopLeft(find.text('나의 명함')).dy, 1040);
      expect(t.getTopLeft(find.byType(SiniearProfileNavigation)).dy, 1304);
      expect(find.byType(SvgPicture), findsNWidgets(7));
      for (final e in find.byType(SiniearRedesignSvg).evaluate()) {
        final w = e.widget as SiniearRedesignSvg;
        expect(
          t.getSize(
            find.byElementPredicate((candidate) => identical(candidate, e)),
          ),
          Size(w.icon.width, w.icon.height),
        );
      }
      expect(t.getSize(find.byType(SiniearProfileAvatar)), const Size(64, 64));
      expect(
        t
            .widget<SiniearProfileNavigation>(
              find.byType(SiniearProfileNavigation),
            )
            .selected,
        SiniearProfileDestination.profile,
      );
      expect(t.takeException(), isNull);
      await capture(t, key, 'n01_preview');
    },
  );
  testWidgets(
    'N02 has edit labels, prefilled values, readonly name and correct field sizes',
    (t) async {
      screen(t, const Size(400, 1520));
      final key = GlobalKey();
      final repo = LocalProfileRepository(
        initial: ProfileData({
          ...fixture().values,
          'intro': '고치는 경험을 나누고,\n새로운 것을 함께 배우는 사람',
          'experience': '30년간 설비를 관리했어요\n고장 원인을 찾고 공구를 다루는 데 익숙해요',
          'activity_goals': ['이웃과 생활용품을 만들며', '경험과 배움을 나누고 싶어요'],
        }),
      );
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: RepaintBoundary(
            key: key,
            child: ManualProfilePage(
              repository: repo,
              editing: true,
              pickPhoto: () async => null,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('‹  내 프로필로 돌아가기'), findsOneWidget);
      expect(find.text('프로필 수정'), findsOneWidget);
      expect(
        t
            .widget<TextField>(
              find.descendant(
                of: field('이름'),
                matching: find.byType(TextField),
              ),
            )
            .readOnly,
        isTrue,
      );
      expect(t.widget<TextFormField>(field('닉네임')).controller!.text, '햇살산책');
      expect(t.widget<TextFormField>(field('직무')).controller!.text, '설비 관리');
      expect(
        t.getSize(
          find.byWidgetPredicate(
            (w) => w is SiniearProfileField && w.label == '기존 약력',
          ),
        ),
        const Size(352, 128),
      );
      expect(find.text('은퇴 후 하고 싶은 일'), findsOneWidget);
      expect(t.takeException(), isNull);
      await capture(t, key, 'n02_preview');
    },
  );
  testWidgets(
    'Home to N01 to N02 saves into profile and home without duplicate routes',
    (t) async {
      screen(t, const Size(400, 1392));
      ProfileData? saved;
      final repo = Profiles();
      await t.pumpWidget(
        SiniearApp(
          showMemberHome: true,
          profileRepository: repo,
          onProfileSaved: (value) => saved = value,
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('나의 소개'));
      await t.pumpAndSettle();
      expect(find.byType(ProfilePage), findsOneWidget);
      await t.tap(find.text('프로필 수정'));
      await t.pumpAndSettle();
      expect(
        t.widget<ManualProfilePage>(find.byType(ManualProfilePage)).editing,
        isTrue,
      );
      await t.enterText(field('닉네임'), '새로운이웃');
      await t.tap(find.text('프로필 저장'));
      await t.pumpAndSettle();
      expect(find.byType(ProfilePage), findsOneWidget);
      expect(saved!.nickname, '새로운이웃');
      expect(find.text('새로운이웃'), findsWidgets);
      await t.tap(find.text('홈'));
      await t.pumpAndSettle();
      expect(find.byType(MemberHomePage), findsOneWidget);
      expect(find.text('새로운이웃님, 반가워요'), findsOneWidget);
      await t.tap(find.text('내 프로필'));
      await t.pumpAndSettle();
      expect(find.byType(ProfilePage), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'N02 conflict and unsaved back keep the draft and N01 stays unchanged',
    (t) async {
      screen(t, const Size(400, 1520));
      final repo = Profiles()..conflict = true;
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ProfilePage(repository: repo),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('프로필 수정'));
      await t.pumpAndSettle();
      await t.enterText(field('닉네임'), '유지할 입력');
      await t.tap(find.text('프로필 저장'));
      await t.pumpAndSettle();
      await t.tap(find.text('‹  내 프로필로 돌아가기'));
      await t.pumpAndSettle();
      expect(find.text('저장하지 않은 내용은 사라져요.'), findsOneWidget);
      await t.tap(find.text('계속 작성'));
      await t.pumpAndSettle();
      expect(t.widget<TextFormField>(field('닉네임')).controller!.text, '유지할 입력');
      expect((await repo.load()).nickname, '햇살산책');
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'N01 read failure retries and long content remains scrollable at 320px and 2x',
    (t) async {
      screen(t, const Size(320, 640));
      final repo = Profiles()..fail = true;
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: ProfilePage(repository: repo),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('프로필 조회 실패'), findsOneWidget);
      repo.fail = false;
      await t.tap(find.text('다시 불러오기'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('모임 소속 명함'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      expect(find.text('모임 소속 명함'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
