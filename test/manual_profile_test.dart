import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/features/profile/profile_repository.dart';
import 'package:siniear_fe/features/profile/manual_profile_page.dart';
import 'package:siniear_fe/app.dart';

class TestProfileRepository extends LocalProfileRepository {
  TestProfileRepository({super.initial});
  final drafts = <ProfileDraft>[];
  bool conflict = false;
  @override
  Future<ProfileData> save(ProfileData original, ProfileDraft draft) async {
    drafts.add(draft);
    if (conflict) throw const ApiException('conflict', status: 409);
    return super.save(original, draft);
  }
}

void main() {
  setUpAll(() async {
    final fonts = FontLoader('Noto Sans KR');
    for (final w in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/NotoSansKR-$w.otf'));
    }
    await fonts.load();
  });
  void screen(WidgetTester t, [Size size = const Size(400, 1520)]) {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    t.view.padding = const FakeViewPadding(top: 32);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetPadding);
  }

  Widget app(ProfileRepository repo, {bool large = false}) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: SiniearTheme.light,
    locale: const Locale('ko', 'KR'),
    supportedLocales: const [Locale('ko', 'KR')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: large
        ? (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2),
              viewInsets: const EdgeInsets.only(bottom: 200),
            ),
            child: child!,
          )
        : null,
    home: ManualProfilePage(repository: repo, pickPhoto: () async => null),
  );
  Finder field(String label) => find.descendant(
    of: find.byWidgetPredicate(
      (w) => w is SiniearProfileField && w.label == label,
    ),
    matching: find.byType(TextFormField),
  );
  Future<void> see(WidgetTester t, Finder f, [double delta = 250]) async {
    await t.scrollUntilVisible(
      f,
      delta,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
  }

  testWidgets(
    'N02-A renders exact Figma field heights, avatar asset and footer',
    (t) async {
      screen(t);
      final key = GlobalKey();
      await t.pumpWidget(
        RepaintBoundary(key: key, child: app(LocalProfileRepository())),
      );
      await t.pumpAndSettle();
      expect(t.getTopLeft(find.text('프로필 작성')).dy, 80);
      expect(t.getTopLeft(find.text('프로필 사진')).dy, 160);
      expect(t.getSize(find.byType(SiniearProfileAvatar)), const Size(64, 64));
      expect(t.getSize(find.byType(SvgPicture)), const Size(32, 32));
      expect(t.getTopLeft(field('이름')).dy, 288);
      expect(t.widget<TextFormField>(field('이름')).enabled, isTrue);
      expect(
        t
            .widget<TextField>(
              find.descendant(
                of: field('이름'),
                matching: find.byType(TextField),
              ),
            )
            .readOnly,
        isFalse,
      );
      expect(
        t.getSize(
          find.byWidgetPredicate(
            (w) => w is SiniearProfileField && w.label == '나를 소개하는 한마디 (선택)',
          ),
        ),
        const Size(352, 128),
      );
      expect(
        t.getTopLeft(find.widgetWithText(FilledButton, '프로필 저장')).dy,
        1448,
      );
      expect(
        InputDecorator.containerOf(
          t.element(
            find.descendant(
              of: field('나를 소개하는 한마디 (선택)'),
              matching: find.byType(EditableText),
            ),
          ),
        )!.size.height,
        96,
      );
      expect(t.takeException(), isNull);
      if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
        await t.runAsync(() async {
          final b =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await b.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'build/n02a_preview.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    },
  );
  testWidgets(
    'Form saves entered optional values and choices without sending an unchanged name',
    (t) async {
      screen(t);
      final repo = TestProfileRepository();
      await t.pumpWidget(app(repo));
      await t.pumpAndSettle();
      await t.enterText(field('닉네임 (선택)'), '햇살친구');
      await t.tap(find.widgetWithText(OutlinedButton, '닉네임'));
      await t.pumpAndSettle();
      await t.enterText(field('나를 소개하는 한마디 (선택)'), '함께 만들어요');
      await t.tap(find.widgetWithText(OutlinedButton, '선택하지 않음'));
      await t.pumpAndSettle();
      await t.tap(find.text('60대'));
      await t.pumpAndSettle();
      await t.tap(find.text('캐릭터·사진 선택'));
      await t.pumpAndSettle();
      await t.tap(find.text('기본 캐릭터'));
      await t.pumpAndSettle();
      await t.tap(find.text('이 모습 사용하기'));
      await t.pumpAndSettle();
      await t.tap(find.text('프로필 저장'));
      await t.pumpAndSettle();
      expect(repo.drafts, hasLength(1));
      final fields = repo.drafts.single.fields;
      expect(fields['nickname'], '햇살친구');
      expect(fields['intro'], '함께 만들어요');
      expect(fields['age_band'], '60대');
      expect(fields['avatar_key'], 'default');
      expect(fields.containsKey('name'), isFalse);
      expect(find.text('미리보기에 저장했어요. 서버에는 전송하지 않았어요.'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Accounts without legal name cannot select legal-name card mode',
    (t) async {
      screen(t);
      final repo = LocalProfileRepository(
        initial: ProfileData({
          ...ProfileData.sample.values,
          'name': null,
          'card_name_mode': 'nickname',
        }),
      );
      await t.pumpWidget(app(repo));
      await t.pumpAndSettle();
      expect(
        t
            .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, '이름'))
            .onPressed,
        isNull,
      );
      expect(find.text('현재 이름 정보가 없어 닉네임으로 표시해요.'), findsOneWidget);
    },
  );
  testWidgets(
    'Conflict keeps entered values and requires explicit reload instead of silent overwrite',
    (t) async {
      screen(t);
      final repo = TestProfileRepository()..conflict = true;
      await t.pumpWidget(app(repo));
      await t.pumpAndSettle();
      await t.enterText(field('닉네임 (선택)'), '유지할 이름');
      await t.tap(find.text('프로필 저장'));
      await t.pumpAndSettle();
      await see(t, find.text('최신 프로필 불러오기'));
      await t.tap(find.text('최신 프로필 불러오기'));
      await t.pumpAndSettle();
      await t.tap(find.text('계속 작성'));
      await t.pumpAndSettle();
      await see(t, field('닉네임 (선택)'), -300);
      expect(
        t.widget<TextFormField>(field('닉네임 (선택)')).controller!.text,
        '유지할 이름',
      );
      expect(repo.drafts, hasLength(1));
    },
  );
  for (final realName in <String?>[null, '김이웃']) {
    testWidgets(
      'Name can be edited and saved independently of nickname: $realName',
      (t) async {
        screen(t);
        final repo = TestProfileRepository(
          initial: ProfileData({
            ...ProfileData.sample.values,
            'name': realName,
            'nickname': '내닉네임',
            'card_name_mode': 'nickname',
          }),
        );
        Widget editor() => MaterialApp(
          key: UniqueKey(),
          theme: SiniearTheme.light,
          home: ManualProfilePage(repository: repo, editing: true),
        );
        await t.pumpWidget(editor());
        await t.pumpAndSettle();
        await t.enterText(field('이름'), '  새이름  ');
        await t.pumpAndSettle();
        expect(t.widget<TextFormField>(field('닉네임')).controller!.text, '내닉네임');
        expect(
          t
              .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, '이름'))
              .onPressed,
          isNotNull,
        );
        await t.tap(find.widgetWithText(OutlinedButton, '이름'));
        await t.tap(find.text('프로필 저장'));
        await t.pumpAndSettle();
        expect(repo.drafts.single.fields['name'], '새이름');
        expect((await repo.load()).name, '새이름');
        expect((await repo.load()).nickname, '내닉네임');
        expect((await repo.load()).text('card_name_mode'), 'name');
        await t.pumpWidget(editor());
        await t.pumpAndSettle();
        expect(t.widget<TextFormField>(field('이름')).controller!.text, '새이름');
        expect(t.takeException(), isNull);
      },
    );
    testWidgets('Nickname changes never populate the name field: $realName', (
      t,
    ) async {
      screen(t);
      final repo = TestProfileRepository(
        initial: ProfileData({
          ...ProfileData.sample.values,
          'name': realName,
          'nickname': '기존닉네임',
          'card_name_mode': 'nickname',
        }),
      );
      Widget editor() => MaterialApp(
        key: UniqueKey(),
        theme: SiniearTheme.light,
        home: ManualProfilePage(repository: repo, editing: true),
      );
      await t.pumpWidget(editor());
      await t.pumpAndSettle();
      expect(
        t.widget<TextFormField>(field('이름')).controller!.text,
        realName ?? '',
      );
      await t.enterText(field('닉네임'), '바꾼닉네임');
      expect(
        t.widget<TextFormField>(field('이름')).controller!.text,
        realName ?? '',
      );
      await t.tap(find.text('프로필 저장'));
      await t.pumpAndSettle();
      expect(repo.drafts.single.fields.containsKey('name'), isFalse);
      expect((await repo.load()).name, realName);
      await t.pumpWidget(editor());
      await t.pumpAndSettle();
      expect(
        t.widget<TextFormField>(field('이름')).controller!.text,
        realName ?? '',
      );
      expect(t.widget<TextFormField>(field('닉네임')).controller!.text, '바꾼닉네임');
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('An existing name cannot be saved as whitespace', (t) async {
    screen(t);
    final repo = TestProfileRepository();
    await t.pumpWidget(app(repo));
    await t.pumpAndSettle();
    await t.enterText(field('이름'), '   ');
    await t.tap(find.text('프로필 저장'));
    await t.pumpAndSettle();
    expect(repo.drafts, isEmpty);
    expect(find.text('이름을 입력해 주세요.'), findsWidgets);
  });
  testWidgets(
    'N00-A direct authoring opens N02-A and returns saved identity to home',
    (t) async {
      screen(t);
      await t.pumpWidget(
        const SiniearApp(showFirstVisitHome: true, nickname: '홍길동'),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('직접 작성하기'));
      await t.pumpAndSettle();
      expect(find.byType(ManualProfilePage), findsOneWidget);
      await t.enterText(field('닉네임 (선택)'), '우리동네친구');
      await t.tap(find.text('프로필 저장'));
      await t.pumpAndSettle();
      expect(find.text('우리동네친구님, 반가워요'), findsOneWidget);
    },
  );
  testWidgets('N02-A is usable on narrow screen with large text and keyboard', (
    t,
  ) async {
    screen(t, const Size(320, 600));
    await t.pumpWidget(app(LocalProfileRepository(), large: true));
    await t.pumpAndSettle();
    await see(t, field('닉네임 (선택)'));
    await t.enterText(field('닉네임 (선택)'), '이웃친구');
    expect(find.text('프로필 저장').hitTestable(), findsOneWidget);
    expect(
      t.getBottomRight(find.byType(FilledButton)).dy,
      lessThanOrEqualTo(400),
    );
    expect(t.takeException(), isNull);
  });
  testWidgets('Selected photo is previewed and passed to save', (t) async {
    screen(t);
    late ProfilePhoto selected;
    await t.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawColor(const Color(0xFFFFFFFF), ui.BlendMode.src);
      final picture = recorder.endRecording();
      final image = await picture.toImage(2, 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      selected = ProfilePhoto(bytes!.buffer.asUint8List(), 'image/png');
      image.dispose();
      picture.dispose();
    });
    final repo = TestProfileRepository();
    await t.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        home: ManualProfilePage(
          repository: repo,
          pickPhoto: () async => selected,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('캐릭터·사진 선택'));
    await t.pumpAndSettle();
    await t.tap(find.text('사진 선택'));
    await t.pumpAndSettle();
    await t.tap(find.text('이 모습 사용하기'));
    await t.pumpAndSettle();
    expect(
      t.widget<SiniearProfileAvatar>(find.byType(SiniearProfileAvatar)).image,
      isA<MemoryImage>(),
    );
    await t.tap(find.text('프로필 저장'));
    await t.pumpAndSettle();
    expect(repo.drafts.single.photo, same(selected));
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'N11 cancellation keeps the existing photo and the rest of the profile draft',
    (t) async {
      screen(t);
      final repo = TestProfileRepository(
        initial: ProfileData({
          ...ProfileData.sample.values,
          'photo_id': 'existing-photo',
          'avatar_key': 'default',
        }),
      );
      await t.pumpWidget(app(repo));
      await t.pumpAndSettle();
      await t.enterText(field('닉네임 (선택)'), '유지할 닉네임');
      await t.tap(find.text('캐릭터·사진 선택'));
      await t.pumpAndSettle();
      await t.tap(find.text('기본 캐릭터'));
      await t.pumpAndSettle();
      await t.tap(find.text('‹  프로필 수정으로 돌아가기'));
      await t.pumpAndSettle();
      expect(find.text('선택한 모습은 적용되지 않아요.'), findsOneWidget);
      await t.tap(find.text('나가기'));
      await t.pumpAndSettle();
      await t.tap(find.text('프로필 저장'));
      await t.pumpAndSettle();
      expect(repo.drafts.single.fields['photo_id'], 'existing-photo');
      expect(repo.drafts.single.fields['nickname'], '유지할 닉네임');
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'N11 selecting the default clears the saved photo only when the profile is saved',
    (t) async {
      screen(t);
      final repo = TestProfileRepository(
        initial: ProfileData({
          ...ProfileData.sample.values,
          'photo_id': 'existing-photo',
          'avatar_key': 'leaf',
        }),
      );
      await t.pumpWidget(app(repo));
      await t.pumpAndSettle();
      await t.tap(find.text('캐릭터·사진 선택'));
      await t.pumpAndSettle();
      await t.tap(find.text('기본 캐릭터'));
      await t.pumpAndSettle();
      await t.tap(find.text('이 모습 사용하기'));
      await t.pumpAndSettle();
      expect(repo.drafts, isEmpty);
      expect((await repo.load()).values['photo_id'], 'existing-photo');
      await t.tap(find.text('프로필 저장'));
      await t.pumpAndSettle();
      expect(repo.drafts.single.fields['photo_id'], isNull);
      expect(repo.drafts.single.fields['avatar_key'], 'default');
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Leaving dirty editor requires confirmation and cancel preserves inputs',
    (t) async {
      screen(t);
      await t.pumpWidget(
        const SiniearApp(showFirstVisitHome: true, nickname: '홍길동'),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('직접 작성하기'));
      await t.pumpAndSettle();
      await t.enterText(field('닉네임 (선택)'), '아직 저장 안 함');
      await t.tap(find.text('‹  홈으로 돌아가기'));
      await t.pumpAndSettle();
      expect(find.text('저장하지 않은 내용은 사라져요.'), findsOneWidget);
      await t.tap(find.text('계속 작성'));
      await t.pumpAndSettle();
      expect(
        t.widget<TextFormField>(field('닉네임 (선택)')).controller!.text,
        '아직 저장 안 함',
      );
      await t.tap(find.text('‹  홈으로 돌아가기'));
      await t.pumpAndSettle();
      await t.tap(find.text('나가기'));
      await t.pumpAndSettle();
      expect(find.text('홍길동님, 반가워요'), findsOneWidget);
    },
  );
  testWidgets(
    'Validation still blocks invalid list values after scrolling them offscreen',
    (t) async {
      screen(t, const Size(400, 800));
      final repo = TestProfileRepository();
      await t.pumpWidget(app(repo));
      await t.pumpAndSettle();
      await see(t, field('관심사 (선택)'));
      await t.enterText(field('관심사 (선택)'), '가' * 51);
      await see(t, field('닉네임 (선택)'), -300);
      await t.tap(find.text('프로필 저장'));
      await t.pumpAndSettle();
      expect(repo.drafts, isEmpty);
      expect(find.byType(SnackBar), findsOneWidget);
    },
  );
}
