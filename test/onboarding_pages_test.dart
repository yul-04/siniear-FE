import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/main.dart';
import 'package:siniear_fe/api/api_config.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/auth/activity_region.dart';
import 'package:siniear_fe/features/auth/onboarding_pages.dart';
import 'package:siniear_fe/features/auth/auth_gate.dart';
import 'package:siniear_fe/features/auth/auth_controller.dart';

class _Store implements SessionStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String value) async {
    this.value = value;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('Noto Sans KR');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      loader.addFont(rootBundle.load('assets/fonts/NotoSansKR-$weight.otf'));
    }
    await loader.load();
  });
  void screen(WidgetTester tester, [Size size = const Size(400, 1040)]) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = const FakeViewPadding(top: 32);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetPadding);
  }

  Widget app(Widget page, {bool large = false}) => MaterialApp(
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
    home: page,
  );
  Future<void> capture(WidgetTester tester, GlobalKey key, int page) async {
    if (!const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) return;
    await tester.runAsync(() async {
      final b =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await b.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'build/l0${page}_preview.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  testWidgets(
    'L03 matches Figma layout with fixed footer and bottom guidance',
    (tester) async {
      screen(tester);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: app(
            OnboardingFlow(onSubmit: (_, __) async {}, onBackToLogin: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('이름과 활동 지역을\n알려주세요')).dy, 80);
      expect(tester.getTopLeft(find.text('카카오 계정 연결 완료')).dy, 216);
      expect(tester.getSize(find.byType(TextFormField)), const Size(352, 56));
      expect(tester.getTopLeft(find.byType(TextFormField)).dy, 360);
      expect(
        tester
            .getTopLeft(find.widgetWithText(OutlinedButton, '지역을 선택해 주세요'))
            .dy,
        472,
      );
      expect(tester.getTopLeft(find.text('프로필 사진과 자기소개는 나중에 채워도 돼요')).dy, 912);
      expect(
        tester.getTopLeft(find.widgetWithText(FilledButton, '활동 지역 선택하기')).dy,
        968,
      );
      await capture(tester, key, 3);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('L04 matches Figma region fields, preview and footer', (
    tester,
  ) async {
    screen(tester);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: app(
          RegionSelectionPage(
            selected: ActivityRegions.dongjak,
            onChanged: (_) {},
            onBack: () {},
            onStart: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('활동 지역 선택')).dy, 80);
    expect(
      tester.getTopLeft(find.widgetWithText(OutlinedButton, '서울특별시')).dy,
      232,
    );
    expect(
      tester.getTopLeft(find.widgetWithText(OutlinedButton, '동작구')).dy,
      344,
    );
    expect(tester.getTopLeft(find.text('서울 동작구')).dy, 440);
    expect(tester.getTopLeft(find.text('지역은 내 프로필에서 다시 변경할 수 있어요')).dy, 912);
    expect(
      tester.getTopLeft(find.widgetWithText(FilledButton, '이 지역으로 시작하기')).dy,
      968,
    );
    await capture(tester, key, 4);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Name validation, region change, back navigation and duplicate save guard',
    (tester) async {
      screen(tester);
      final save = Completer<void>();
      final submissions = <(String, String)>[];
      await tester.pumpWidget(
        app(
          OnboardingFlow(
            onSubmit: (name, region) {
              submissions.add((name, region.code));
              return save.future;
            },
            onBackToLogin: () {},
          ),
        ),
      );
      await tester.tap(find.text('활동 지역 선택하기'));
      await tester.pumpAndSettle();
      expect(find.text('이름을 입력해 주세요.'), findsOneWidget);
      expect(find.text('활동 지역 선택'), findsNothing);
      await tester.enterText(find.byType(TextFormField), '  이웃친구  ');
      await tester.tap(find.text('활동 지역 선택하기'));
      await tester.pumpAndSettle();
      expect(submissions, isEmpty);
      await tester.tap(find.widgetWithText(OutlinedButton, '동작구'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, '종로구'));
      await tester.pumpAndSettle();
      expect(find.text('서울 종로구'), findsOneWidget);
      await tester.tap(find.text('‹  이름과 활동 지역 설정'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        '  이웃친구  ',
      );
      expect(find.text('서울 종로구'), findsOneWidget);
      await tester.tap(find.text('활동 지역 선택하기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('이 지역으로 시작하기'));
      await tester.pump();
      expect(submissions, [('이웃친구', '11110')]);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      save.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('L03 remains usable with 2x text, narrow screen and keyboard', (
    tester,
  ) async {
    screen(tester, const Size(320, 600));
    await tester.pumpWidget(
      app(
        OnboardingFlow(onSubmit: (_, __) async {}, onBackToLogin: () {}),
        large: true,
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byType(TextFormField),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byType(TextFormField), '이웃친구');
    expect(find.text('활동 지역 선택하기').hitTestable(), findsOneWidget);
    expect(
      tester.getBottomRight(find.byType(FilledButton)).dy,
      lessThanOrEqualTo(400),
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'First Kakao login follows L03 then L04 and saves only on confirmation; failed save can retry',
    (tester) async {
      screen(tester);
      const base = ApiConfig(
        origin: 'https://example.test',
        userId: '',
        seniorId: '',
        token: '',
      );
      final store = _Store();
      var attempts = 0;
      bool created = false;
      late AuthController auth;
      http.Response reply(Object data, [int status = 200]) => http.Response(
        jsonEncode(data),
        status,
        headers: {'content-type': 'application/json'},
      );
      final api = ApiClient(
        base,
        configProvider: () => auth.config,
        client: MockClient((r) async {
          if (r.url.path.endsWith('/auth/kakao')) {
            return reply({
              'access_token': 'access',
              'refresh_token': 'refresh',
              'user_id': 'user',
              'expires_in': 3600,
            });
          }
          if (r.url.path.endsWith('/users/me')) {
            return reply({
              'user_id': 'user',
              'senior_id': created ? 'profile' : null,
              'roles': ['senior'],
            });
          }
          if (r.method == 'POST') {
            attempts++;
            expect(r.url.path, '/api/seniors');
            expect(jsonDecode(r.body), {
              'nickname': '김신이어',
              'region_code': '11590',
            });
            if (attempts == 1) {
              return reply({
                'error': {'message': '잠시 후 다시 시도해 주세요.'},
              }, 503);
            }
            created = true;
            return reply({
              'id': 'profile',
              'region_code': '11590',
              'nickname': '김신이어',
            }, 201);
          }
          return reply({
            'id': 'profile',
            'region_code': '11590',
            'nickname': '김신이어',
          });
        }),
      );
      auth = AuthController(
        config: base,
        store: store,
        kakaoSignIn: () async => 'kakao',
        api: api,
      );
      await tester.pumpWidget(
        AuthGate(
          controller: auth,
          loginConfigured: true,
          signedInBuilder: (client) => SiniearApp(
            apiClient: client,
            apiConfig: client.config,
            showFirstVisitHome: auth.createdProfileThisSession,
            nickname: auth.nickname,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('카카오 로그인'));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileSetupPage), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), '김신이어');
      await tester.tap(find.text('활동 지역 선택하기'));
      await tester.pumpAndSettle();
      expect(find.byType(RegionSelectionPage), findsOneWidget);
      expect(attempts, 0);
      await tester.tap(find.text('이 지역으로 시작하기'));
      await tester.pumpAndSettle();
      expect(attempts, 1);
      expect(auth.error, '잠시 후 다시 시도해 주세요.');
      expect(find.text('잠시 후 다시 시도해 주세요.'), findsOneWidget);
      expect(find.text('서울 동작구'), findsOneWidget);
      expect(attempts, 1);
      await tester.tap(find.text('이 지역으로 시작하기'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(find.text('김신이어님, 반가워요'), findsOneWidget);
      expect(find.text('서울 동작구의 이웃을 만나보세요'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
