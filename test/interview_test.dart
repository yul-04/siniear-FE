import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/api/api_config.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/features/profile/interview_repository.dart';
import 'package:siniear_fe/features/profile/interview_page.dart';
import 'package:siniear_fe/features/profile/manual_profile_page.dart';
import 'package:siniear_fe/features/profile/interview_profile_repository.dart';
import 'package:siniear_fe/features/profile/personal_card_page.dart';
import 'package:siniear_fe/features/profile/profile_repository.dart';
import 'package:siniear_fe/features/profile/personal_card_repository.dart';
import 'package:siniear_fe/app.dart';

Map<String, dynamic> state(int version, {bool ready = false}) => {
  'id': 'interview',
  'version': version,
  'profile_version': 1,
  'status': ready ? 'ready' : 'active',
  'next_question': ready
      ? null
      : {'key': 'q$version', 'kind': 'main', 'text': '서버 질문 $version'},
  'draft': ready
      ? {
          'experience': '정리된 약력',
          'interests': ['사진'],
        }
      : null,
};
http.Response response(Object body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
const config = ApiConfig(
  origin: 'https://example.test',
  token: 'token',
  userId: 'u',
  seniorId: 's',
);

void screen(WidgetTester t, [Size size = const Size(400, 1040)]) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 32);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPadding);
}

class PreviewSpy extends LocalInterviewRepository {
  PreviewSpy(super.profiles, super.cards) : super(completedPreview: true);
  Map<String, dynamic>? lastBody;
  @override
  Future<InterviewView> start(String key) async {
    final view = await super.start(key);
    return InterviewView({
      ...view.values,
      'draft': {
        ...?view.draft,
        'intro': '나무로 이웃과 함께하는 사람',
        'activity_goals': ['작은 가구 만들기'],
      },
    });
  }

  @override
  Future<Map<String, dynamic>> preview(
    String id,
    Map<String, dynamic> body,
  ) async {
    lastBody = body;
    return {...await super.preview(id, body), 'fields': <String, dynamic>{}};
  }
}

class FailedPreview extends LocalInterviewRepository {
  FailedPreview(super.profiles, super.cards) : super(completedPreview: true);

  @override
  Future<Map<String, dynamic>> preview(
    String id,
    Map<String, dynamic> body,
  ) async => throw const ApiException('명함 미리보기를 불러오지 못했어요. 다시 시도해 주세요.');
}

void main() {
  setUpAll(() async {
    for (final (family, names) in [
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
      for (final name in names) {
        loader.addFont(rootBundle.load('assets/fonts/$name'));
      }
      await loader.load();
    }
  });
  for (final complete in [false, true]) {
    testWidgets(
      '${complete ? 'N09' : 'N09-A'} matches Figma and never populates results from an existing profile',
      (t) async {
        screen(t);
        final profiles = LocalProfileRepository(
          initial: ProfileData({
            ...ProfileData.sample.values,
            'experience': '기존 비공개 정보',
          }),
        );
        final cards = LocalPersonalCardRepository(profiles);
        final controller = InterviewController(
          LocalInterviewRepository(profiles, cards, completedPreview: complete),
          MemoryInterviewStore(),
        );
        addTearDown(controller.dispose);
        final key = GlobalKey();
        await t.pumpWidget(
          MaterialApp(
            theme: SiniearTheme.light,
            debugShowCheckedModeBanner: false,
            home: RepaintBoundary(
              key: key,
              child: InterviewPage(
                controller: controller,
                profiles: profiles,
                cards: cards,
                firstVisit: !complete,
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(t.getTopLeft(find.text('나의 이야기 나누기')).dy, 80);
        expect(t.getTopLeft(find.byType(TextField)).dy, 880);
        expect(t.getSize(find.byType(TextField)).width, 248);
        expect(find.textContaining('기존 비공개 정보'), findsNothing);
        expect(
          find.byKey(const ValueKey('interview-draft')),
          complete ? findsOneWidget : findsNothing,
        );
        expect(
          find.byType(SiniearProfileChatBubble),
          findsNWidgets(complete ? 4 : 1),
        );
        expect(find.text('설비 관리 30년'), findsNothing);
        expect(find.text(complete ? '정리한 프로필 확인' : '나중에 계속하기'), findsOneWidget);
        expect(t.takeException(), isNull);
        if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
          await t.runAsync(() async {
            final boundary =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await File(
              'build/${complete ? 'n09' : 'n09a'}_preview.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
      },
    );
  }
  test(
    'Start and answers use server keys/versions, and an uncertain answer replays the exact operation once',
    () async {
      final calls = <http.Request>[];
      var lose = true;
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          calls.add(r);
          expect(r.headers['Authorization'], 'Bearer token');
          if (r.url.path == '/api/interviews') {
            expect(r.bodyBytes, isEmpty);
            return response(state(1));
          }
          if (r.url.path.endsWith('/answers')) {
            expect(jsonDecode(r.body), {
              'version': 1,
              'question_key': 'q1',
              'answer': '제 이야기',
              'skip': false,
            });
            if (lose) {
              lose = false;
              throw http.ClientException('lost after commit');
            }
            return response(state(2, ready: true));
          }
          throw StateError('unexpected ${r.url}');
        }),
      );
      addTearDown(api.close);
      final store = MemoryInterviewStore();
      final chat = InterviewController(ApiInterviewRepository(api), store);
      addTearDown(chat.dispose);
      await chat.open();
      await chat.answer('제 이야기');
      expect(chat.pending, isNotNull);
      expect(chat.messages.where((m) => m['user'] == true), isEmpty);
      expect(chat.canAnswer, isFalse);
      final restored = InterviewController(ApiInterviewRepository(api), store);
      addTearDown(restored.dispose);
      await restored.open();
      expect(
        calls[1].headers['Idempotency-Key'],
        calls[2].headers['Idempotency-Key'],
      );
      expect(calls[1].body, calls[2].body);
      expect(restored.messages.where((m) => m['user'] == true), hasLength(1));
      expect(restored.view!.draft!['experience'], '정리된 약력');
      expect(restored.canReview, isTrue);
    },
  );
  test(
    'Resume reads current server state while preserving accepted conversation, and double sends are blocked',
    () async {
      final profiles = LocalProfileRepository(), store = MemoryInterviewStore();
      final repo = LocalInterviewRepository(
        profiles,
        LocalPersonalCardRepository(profiles),
      );
      final chat = InterviewController(repo, store);
      addTearDown(chat.dispose);
      await chat.open();
      await Future.wait([chat.answer('첫 이야기'), chat.answer('중복 이야기')]);
      expect(chat.messages.where((m) => m['user'] == true), hasLength(1));
      final restored = InterviewController(repo, store);
      addTearDown(restored.dispose);
      await restored.open();
      expect(restored.view!.version, 2);
      expect(
        restored.messages.where((m) => m['text'] == '첫 이야기'),
        hasLength(1),
      );
      expect((await profiles.load()).text('experience'), isEmpty);
    },
  );
  test(
    '409 keeps the typed operation and blocks new answers until explicit server reload',
    () async {
      var conflict = true;
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          if (r.method == 'GET') return response(state(2));
          if (r.url.path.endsWith('/answers') && conflict) {
            return http.Response(
              jsonEncode({
                'error': {'code': 'VERSION_CONFLICT', 'message': '충돌'},
              }),
              409,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return response(state(1));
        }),
      );
      addTearDown(api.close);
      final chat = InterviewController(
        ApiInterviewRepository(api),
        MemoryInterviewStore(),
      );
      addTearDown(chat.dispose);
      await chat.open();
      await chat.answer('남겨둔 이야기');
      expect(chat.conflict, isTrue);
      expect(chat.pending!['text'], '남겨둔 이야기');
      expect(chat.canAnswer, isFalse);
      conflict = false;
      await chat.reload();
      expect(chat.view!.version, 2);
      expect(chat.canAnswer, isTrue);
    },
  );
  testWidgets(
    'Conversation opens N02 with the draft and saves profile and card together',
    (t) async {
      screen(t, const Size(400, 1300));
      final profiles = LocalProfileRepository();
      final cards = LocalPersonalCardRepository(profiles);
      final controller = InterviewController(
        LocalInterviewRepository(profiles, cards),
        MemoryInterviewStore(),
      );
      addTearDown(controller.dispose);
      ProfileData? saved;
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  saved = await Navigator.push<ProfileData>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => InterviewPage(
                        controller: controller,
                        profiles: profiles,
                        cards: cards,
                      ),
                    ),
                  );
                },
                child: const Text('시작'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('시작'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), '기계를 돌봤어요');
      await t.tap(find.text('보내기'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), '동네 산책');
      await t.tap(find.text('보내기'));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('interview-draft')), findsOneWidget);
      expect((await profiles.load()).text('experience'), isEmpty);
      await t.tap(find.text('정리한 프로필 확인'));
      await t.pumpAndSettle();
      expect(find.byType(ManualProfilePage), findsOneWidget);
      expect(find.text('프로필 수정'), findsOneWidget);
      expect(find.text('명함 미리보기'), findsNothing);
      expect((await profiles.load()).text('experience'), isEmpty);
      await t.tap(find.text('프로필 저장'));
      await t.pumpAndSettle();
      expect(saved!.text('experience'), '기계를 돌봤어요');
      final card = (await cards.load())!;
      expect(PersonalCardContent.saved(card).text('activity_goals'), '동네 산책');
      expect(card.fields.containsKey('experience'), isFalse);
      expect(find.text('시작'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'N01 opens the real interview flow and later resumes the accepted turn',
    (t) async {
      screen(t);
      await t.pumpWidget(const SiniearApp());
      await t.pumpAndSettle();
      await t.tap(find.text('내 프로필'));
      await t.pumpAndSettle();
      await t.tap(find.text('AI로 프로필 채우기'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), '나의 경험');
      await t.tap(find.text('보내기'));
      await t.pumpAndSettle();
      await t.tap(find.text('나중에 계속하기'));
      await t.pumpAndSettle();
      await t.tap(find.text('AI로 프로필 채우기'));
      await t.pumpAndSettle();
      expect(find.text('나의 경험'), findsOneWidget);
      expect(find.text('앞으로 어떤 하루를 보내고 싶으세요'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'N09 supports a narrow screen, large text and a visible keyboard',
    (t) async {
      screen(t, const Size(320, 700));
      final profiles = LocalProfileRepository(),
          cards = LocalPersonalCardRepository(LocalProfileRepository());
      final chat = InterviewController(
        LocalInterviewRepository(profiles, cards),
        MemoryInterviewStore(),
      );
      addTearDown(chat.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          builder: (_, child) => MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 700),
              textScaler: TextScaler.linear(2),
              viewInsets: EdgeInsets.only(bottom: 220),
            ),
            child: child!,
          ),
          home: InterviewPage(
            controller: chat,
            profiles: profiles,
            cards: cards,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('보내기'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  test(
    'Atomic confirm retains the exact versions, edits and key across an uncertain result and restart',
    () async {
      final confirmations = <http.Request>[];
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          expect(r.method, 'POST');
          if (r.url.path == '/api/interviews') {
            return response(state(3, ready: true));
          }
          expect(r.url.path, '/api/interviews/interview/confirm');
          confirmations.add(r);
          if (confirmations.length == 1) {
            throw http.ClientException('lost after atomic commit');
          }
          return response({
            'interview_id': 'interview',
            'profile': {...ProfileData.sample.values, 'version': 8},
            'card': {},
          });
        }),
      );
      addTearDown(api.close);
      final store = MemoryInterviewStore();
      final first = InterviewController(ApiInterviewRepository(api), store);
      addTearDown(first.dispose);
      await first.open();
      final body = {
        ...const PersonalCardSettings().toJson(),
        'version': 3,
        'profile_version': 7,
        'card_version': 9,
        'profile': {
          'experience': '수정한 내용',
          'avatar_key': 'leaf',
          'photo_id': null,
        },
      };
      await first.confirm(body);
      expect(first.savedProfile, isNull);
      expect(first.pending!['kind'], 'confirm');
      final restored = InterviewController(ApiInterviewRepository(api), store);
      addTearDown(restored.dispose);
      await restored.open();
      expect(restored.savedProfile!.version, 8);
      expect(await store.read(), isNull);
      expect(confirmations[0].body, confirmations[1].body);
      expect(jsonDecode(confirmations[1].body), body);
      expect(
        confirmations[0].headers['Idempotency-Key'],
        confirmations[1].headers['Idempotency-Key'],
      );
    },
  );
  testWidgets(
    'N02 receives generated card fields and preserves the chosen design and visibility on save',
    (t) async {
      screen(t, const Size(400, 1300));
      final profiles = LocalProfileRepository(
        initial: ProfileData({
          ...ProfileData.sample.values,
          'avatar_key': 'leaf',
          'card_name_mode': 'name',
          'job_title': '이전 직무',
          'intro': '이전 소개',
        }),
      );
      final cards = LocalPersonalCardRepository(profiles);
      await cards.save(
        null,
        const PersonalCardSettings(
          style: SiniearPersonalCardStyle.pattern,
          color: SiniearCardColor.blue,
          visibleFields: ['intro', 'job_title', 'activity_goals'],
        ),
      );
      final repo = PreviewSpy(profiles, cards);
      final chat = InterviewController(repo, MemoryInterviewStore());
      addTearDown(chat.dispose);
      await chat.open();
      final editor = InterviewProfileRepository(
        controller: chat,
        profiles: profiles,
        cards: cards,
      );
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ManualProfilePage(repository: editor, editing: true),
        ),
      );
      await t.pumpAndSettle();
      final intro = find.descendant(
        of: find.byWidgetPredicate(
          (w) => w is SiniearProfileField && w.label == '나를 소개하는 한마디',
        ),
        matching: find.byType(TextFormField),
      );
      await t.scrollUntilVisible(
        intro,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        t.widget<TextFormField>(intro).controller!.text,
        '나무로 이웃과 함께하는 사람',
      );
      await t.enterText(intro, '나무로 이웃을 잇는 목수');
      final job = find.descendant(
        of: find.byWidgetPredicate(
          (w) => w is SiniearProfileField && w.label == '직무',
        ),
        matching: find.byType(TextFormField),
      );
      await t.scrollUntilVisible(
        job,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(t.widget<TextFormField>(job).controller!.text, '이전 직무');
      await t.enterText(job, '목수');
      expect((await profiles.load()).text('intro'), '이전 소개');
      await t.tap(find.text('프로필 저장'));
      await t.pumpAndSettle();
      expect(repo.lastBody!['template_key'], 'classic');
      expect(repo.lastBody!['color_code'], '#2062D1');
      expect(repo.lastBody!['visible_fields'], [
        'intro',
        'job_title',
        'activity_goals',
      ]);
      expect(repo.lastBody!['card_version'], 1);
      expect((repo.lastBody!['profile'] as Map)['avatar_key'], 'leaf');
      expect((repo.lastBody!['profile'] as Map)['job_title'], '목수');
      expect((await profiles.load()).text('intro'), '나무로 이웃을 잇는 목수');
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: PersonalCardPage(profiles: profiles, cards: cards),
        ),
      );
      await t.pumpAndSettle();
      final front = t.widget<SiniearPersonalCardFront>(
        find.byType(SiniearPersonalCardFront),
      );
      expect(front.headline, '나무로 이웃을 잇는 목수');
      expect(front.job, '목수');
      expect(front.showAvatar, isFalse);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'N02 keeps edits and reports a failed AI save without saving the card',
    (t) async {
      screen(t, const Size(400, 800));
      final profiles = LocalProfileRepository();
      final cards = LocalPersonalCardRepository(profiles);
      final chat = InterviewController(
        FailedPreview(profiles, cards),
        MemoryInterviewStore(),
      );
      addTearDown(chat.dispose);
      await chat.open();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ManualProfilePage(
            repository: InterviewProfileRepository(
              controller: chat,
              profiles: profiles,
              cards: cards,
            ),
            editing: true,
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('프로필 저장'));
      await t.pumpAndSettle();
      expect(
        find.text('명함 미리보기를 불러오지 못했어요. 다시 시도해 주세요.').hitTestable(),
        findsOneWidget,
      );
      expect(find.text('프로필 저장').hitTestable(), findsOneWidget);
      expect((await profiles.load()).text('experience'), isEmpty);
      expect(await cards.load(), isNull);
      expect(t.takeException(), isNull);
    },
  );
  test(
    'A session already confirmed elsewhere clears its checkpoint so another conversation can start',
    () async {
      final store = MemoryInterviewStore();
      await store.write({'view': state(2), 'messages': [], 'pending': null});
      var starts = 0;
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          if (r.method == 'GET') {
            return response({
              ...state(3),
              'status': 'confirmed',
              'next_question': null,
            });
          }
          starts++;
          return response(state(1));
        }),
      );
      addTearDown(api.close);
      final chat = InterviewController(ApiInterviewRepository(api), store);
      addTearDown(chat.dispose);
      await chat.open();
      expect(chat.view!.status, 'confirmed');
      expect(await store.read(), isNull);
      await chat.open();
      expect(starts, 1);
      expect(chat.canAnswer, isTrue);
    },
  );
  testWidgets(
    'First visit starts an empty interview and its back link returns home',
    (t) async {
      screen(t);
      await t.pumpWidget(const SiniearApp(showFirstVisitHome: true));
      await t.pumpAndSettle();
      await t.tap(find.text('AI와 이야기하며 만들기'));
      await t.pumpAndSettle();
      expect(find.byType(InterviewPage), findsOneWidget);
      expect(find.byKey(const ValueKey('interview-draft')), findsNothing);
      await t.tap(find.text('‹  홈으로 돌아가기'));
      await t.pumpAndSettle();
      expect(find.text('처음 오셨네요'), findsOneWidget);
      Navigator.pushNamed(t.element(find.text('처음 오셨네요')), '/interview-start');
      await t.pumpAndSettle();
      await t.tap(find.text('‹  홈으로 돌아가기'));
      await t.pumpAndSettle();
      expect(find.text('처음 오셨네요'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
