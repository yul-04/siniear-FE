import 'dart:async';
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
import 'package:siniear_fe/features/meetings/encouragement_page.dart';
import 'package:siniear_fe/features/meetings/encouragement_repository.dart';
import 'package:siniear_fe/features/meetings/meeting_data.dart';
import 'package:siniear_fe/features/meetings/meeting_repository.dart';
import 'package:siniear_fe/features/meetings/my_meetings_page.dart';

const config = ApiConfig(
  origin: 'https://example.test',
  userId: 'user',
  seniorId: 'senior',
  token: 'token',
);
final end = DateTime(2026, 11, 28, 17);
MeetingDetail meeting({bool group = true}) => MeetingDetail(
  id: 'meeting',
  title: '함께 걷는 동네 한 바퀴',
  category: '산책',
  when: '11월 28일',
  location: '공원',
  participants: 3,
  capacity: 8,
  clubId: group ? 'group' : null,
  startAt: end.subtract(const Duration(hours: 1)),
  endAt: end,
);
http.Response json(Object data, [int status = 200]) => http.Response(
  jsonEncode(data),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
Map<String, dynamic> message(Map<String, dynamic> body) => {
  'id': 'message',
  'meeting_id': 'meeting',
  'tags': body['tags'],
  'text': body['text'],
  'version': 1,
  'created_at': '2026-11-29T00:00:00Z',
};

class FakeRepository extends EncouragementRepository {
  @override
  String account = 'user';
  final requests = <(String, Map<String, dynamic>, String)>[];
  ApiException? error;
  Completer<void>? gate;
  @override
  Future<List<EncouragementRecipient>> recipients(String groupId) async =>
      const [
        EncouragementRecipient('card1', '김영수'),
        EncouragementRecipient('card2', '박정희'),
      ];
  @override
  Future<Map<String, dynamic>> send(
    String meetingId,
    Map<String, dynamic> body,
    String key,
  ) async {
    requests.add((meetingId, body, key));
    if (gate != null) await gate!.future;
    if (error != null) throw error!;
    return message(body);
  }
}

class FailingStore extends MemoryEncouragementStore {
  bool fail = true;
  @override
  Future<void> write(String id, Map<String, dynamic> data) async {
    if (fail) throw StateError('storage unavailable');
    await super.write(id, data);
  }
}

class SuccessFailingStore extends MemoryEncouragementStore {
  bool failSuccess = true;
  @override
  Future<void> write(String id, Map<String, dynamic> data) async {
    if (failSuccess && data.values.any((record) => record['sent'] == true)) {
      throw StateError('success journal unavailable');
    }
    await super.write(id, data);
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
  test(
    'Recipient lists paginate both sources and match own card pair and group; never query owner-only registrations',
    () async {
      final paths = <String>[];
      Map<String, dynamic> exchange(
        String id, {
        String own = 'own',
        String group = 'group',
        String kind = 'group',
      }) => {
        'my_card_id': own,
        'peer_card': {
          'id': id,
          'name': id,
          'kind': kind,
          'group': {'id': group},
        },
      };
      final api = ApiClient(
        config,
        client: MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer token');
          final path = request.url.path;
          paths.add(path);
          final next = request.url.queryParameters['cursor'];
          if (path == '/api/me/memberships') {
            return json({
              'items': next == null
                  ? [
                      {'group_id': 'other', 'card_id': 'other-own'},
                    ]
                  : [
                      {'group_id': 'group', 'card_id': 'own'},
                    ],
              'next_cursor': next == null ? 'm2' : null,
            });
          }
          expect(path, '/api/me/exchanges');
          return json({
            'items': next == null
                ? [
                    exchange('a'),
                    exchange('wrong-pair', own: 'other-own'),
                    exchange('personal', kind: 'personal'),
                    exchange('own'),
                  ]
                : [
                    exchange('b'),
                    exchange('a'),
                    exchange('wrong-group', group: 'other'),
                  ],
            'next_cursor': next == null ? 'e2' : null,
          });
        }),
      );
      addTearDown(api.close);
      final recipients = await ApiEncouragementRepository(
        api,
      ).recipients('group');
      expect(recipients.map((r) => r.cardId), ['a', 'b']);
      expect(paths, [
        '/api/me/memberships',
        '/api/me/memberships',
        '/api/me/exchanges',
        '/api/me/exchanges',
      ]);
    },
  );

  test(
    'POST uses recipient card ID, bearer and required idempotency header; response version is persisted',
    () async {
      final api = ApiClient(
        config,
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/meetings/meeting/encouragements');
          expect(request.headers['Authorization'], 'Bearer token');
          expect(
            request.headers['Idempotency-Key'],
            matches(
              RegExp(
                r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
              ),
            ),
          );
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body, {
            'recipient_card_id': 'card1',
            'tags': ['kind', 'warmhearted'],
            'text': '고마워요',
          });
          return json(message(body), 201);
        }),
      );
      addTearDown(api.close);
      final store = MemoryEncouragementStore();
      final journal = EncouragementJournal(
        ApiEncouragementRepository(api),
        store,
        'meeting',
      );
      await journal.load();
      await journal.send('card1', ['kind', 'warmhearted'], ' 고마워요 ');
      final saved = (await store.read('meeting'))['card1'];
      expect(saved['message']['id'], 'message');
      expect(saved['message']['version'], 1);
      expect(journal.sent('card1'), isTrue);
    },
  );

  test(
    'Uncertain retry after restart replays original key and full body despite a changed draft',
    () async {
      final repo = FakeRepository()
        ..error = const ApiException('timeout', uncertain: true);
      final store = MemoryEncouragementStore();
      final journal = EncouragementJournal(repo, store, 'meeting');
      await journal.load();
      await expectLater(
        journal.send('card1', ['kind'], '처음 문구'),
        throwsA(isA<ApiException>()),
      );
      final first = repo.requests.single;
      final restored = EncouragementJournal(repo, store, 'meeting');
      await restored.load();
      expect(restored.sent('card1'), isFalse);
      expect(restored.pending('card1'), isNotNull);
      repo.error = null;
      await restored.send('card1', ['fun'], '다른 문구');
      expect(repo.requests.last.$2, first.$2);
      expect(repo.requests.last.$3, first.$3);
      await restored.send('card1', ['fun'], 'duplicate');
      expect(repo.requests, hasLength(2));
    },
  );

  test(
    'Validation/forbidden failures retain editable draft, exists stops duplicate submission',
    () async {
      final repo = FakeRepository()
        ..error = const ApiException(
          'forbidden',
          status: 403,
          code: 'ENCOURAGEMENT_FORBIDDEN',
        );
      final journal = EncouragementJournal(
        repo,
        MemoryEncouragementStore(),
        'meeting',
      );
      await journal.load();
      await expectLater(
        journal.send('card1', ['kind'], ''),
        throwsA(isA<ApiException>()),
      );
      expect(journal.sent('card1'), isFalse);
      expect(journal.pending('card1'), isNull);
      repo.error = const ApiException(
        'exists',
        status: 409,
        code: 'ENCOURAGEMENT_EXISTS',
      );
      await expectLater(
        journal.send('card1', ['kind'], ''),
        throwsA(isA<ApiException>()),
      );
      expect(journal.sent('card1'), isTrue);
      await journal.send('card1', ['kind'], '');
      expect(repo.requests, hasLength(2));
    },
  );

  test(
    'Journal failure prevents POST; account change after an await prevents a cross-account POST',
    () async {
      final repo = FakeRepository();
      final store = FailingStore();
      final journal = EncouragementJournal(repo, store, 'meeting');
      await journal.load();
      await expectLater(journal.send('card1', ['kind'], ''), throwsStateError);
      expect(repo.requests, isEmpty);
      repo.account = 'different';
      store.fail = false;
      await expectLater(
        journal.send('card1', ['kind'], ''),
        throwsA(isA<ApiException>()),
      );
      expect(repo.requests, isEmpty);
    },
  );

  test(
    'Double submission is coalesced, and changed account response never marks success',
    () async {
      final repo = FakeRepository()..gate = Completer<void>();
      final store = MemoryEncouragementStore();
      final journal = EncouragementJournal(repo, store, 'meeting');
      await journal.load();
      final first = journal.send('card1', ['kind'], '');
      await Future<void>.delayed(Duration.zero);
      await journal.send('card1', ['kind'], '');
      expect(repo.requests, hasLength(1));
      repo.account = 'other';
      repo.gate!.complete();
      await expectLater(first, throwsA(isA<ApiException>()));
      expect((await store.read('meeting'))['card1']['sent'], isNull);
    },
  );

  test(
    'Success persistence failure retains the pending request across restart',
    () async {
      final repo = FakeRepository();
      final store = SuccessFailingStore();
      final journal = EncouragementJournal(repo, store, 'meeting');
      await journal.load();
      await expectLater(journal.send('card1', ['kind'], ''), throwsStateError);
      expect(journal.sent('card1'), isFalse);
      final key = repo.requests.single.$3;
      final restarted = EncouragementJournal(repo, store, 'meeting');
      await restarted.load();
      store.failSuccess = false;
      await restarted.send('card1', ['fun'], 'changed');
      expect(repo.requests.last.$3, key);
      expect(repo.requests.last.$2, repo.requests.first.$2);
      expect(restarted.sent('card1'), isTrue);
    },
  );

  test(
    'Account change during pagination never reuses the prior account cursor',
    () async {
      var current = config;
      var calls = 0;
      final api = ApiClient(
        config,
        configProvider: () => current,
        client: MockClient((request) async {
          calls++;
          current = config.copyWith(userId: 'other');
          return json({'items': [], 'next_cursor': 'old-account-cursor'});
        }),
      );
      addTearDown(api.close);
      await expectLater(
        ApiEncouragementRepository(api).recipients('group'),
        throwsA(isA<ApiException>()),
      );
      expect(calls, 1);
    },
  );

  test(
    'Malformed successful POST is uncertain, and retains its original retry key',
    () async {
      final api = ApiClient(
        config,
        client: MockClient((request) async => json({'id': 'bad'}, 201)),
      );
      addTearDown(api.close);
      final journal = EncouragementJournal(
        ApiEncouragementRepository(api),
        MemoryEncouragementStore(),
        'meeting',
      );
      await journal.load();
      await expectLater(
        journal.send('card1', ['kind'], ''),
        throwsA(
          isA<ApiException>().having((e) => e.uncertain, 'uncertain', true),
        ),
      );
      expect(journal.pending('card1'), isNotNull);
      expect(journal.sent('card1'), isFalse);
    },
  );

  Future<void> pump(
    WidgetTester t, {
    FakeRepository? repo,
    MemoryEncouragementStore? store,
    DateTime? now,
    bool group = true,
    double scale = 1,
  }) async {
    t.view.physicalSize = const Size(400, 1040);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: EncouragementPage(
          meeting: meeting(group: group),
          repository: repo ?? FakeRepository(),
          store: store ?? MemoryEncouragementStore(),
          now: () => now ?? DateTime(2026, 11, 29),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Finder getButton() => find.widgetWithText(FilledButton, '응원 보내기');

  testWidgets(
    'R02 -> R02-B -> R02-C sends selected tags and text, announces success and clears fields for the next member',
    (t) async {
      final repo = FakeRepository();
      await pump(t, repo: repo);
      expect(t.widget<FilledButton>(getButton()).onPressed, isNull);
      await t.tap(find.text('친절해요'));
      await t.pump();
      expect(t.widget<FilledButton>(getButton()).onPressed, isNotNull);
      await t.ensureVisible(find.byType(TextField));
      await t.enterText(find.byType(TextField), '고마웠어요');
      await t.tap(getButton());
      await t.pumpAndSettle();
      expect(find.text('김영수 님에게 응원을 보냈어요'), findsOneWidget);
      expect(repo.requests.single.$2, {
        'recipient_card_id': 'card1',
        'tags': ['kind'],
        'text': '고마웠어요',
      });
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(t.widget<FilledButton>(getButton()).onPressed, isNull);
      await t.ensureVisible(find.text('김영수'));
      await t.tap(find.text('김영수'));
      await t.pump();
      await t.tap(find.text('친절해요'));
      await t.pump();
      await t.tap(getButton());
      await t.pumpAndSettle();
      expect(repo.requests.last.$2['recipient_card_id'], 'card2');
      expect(find.text('모든 회원에게 응원을 보냈어요.'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    '403 keeps selected tags and text; uncertain result locks editing and retry sends the same request',
    (t) async {
      final repo = FakeRepository()
        ..error = const ApiException(
          'forbidden',
          code: 'ENCOURAGEMENT_FORBIDDEN',
          status: 403,
        );
      await pump(t, repo: repo);
      await t.tap(find.text('친절해요'));
      await t.enterText(find.byType(TextField), '저장할 내용');
      await t.tap(getButton());
      await t.pumpAndSettle();
      expect(find.text('김영수 님에게 응원을 보냈어요'), findsNothing);
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        '저장할 내용',
      );
      repo.error = const ApiException('timeout', uncertain: true);
      await t.tap(getButton());
      await t.pumpAndSettle();
      expect(t.widget<TextField>(find.byType(TextField)).enabled, isFalse);
      final pending = repo.requests.last;
      repo.error = null;
      await t.tap(find.text('전송 결과 다시 확인'));
      await t.pumpAndSettle();
      expect(repo.requests.last.$2, pending.$2);
      expect(repo.requests.last.$3, pending.$3);
      expect(find.text('김영수 님에게 응원을 보냈어요'), findsOneWidget);
    },
  );

  testWidgets(
    'The 72-hour boundary is inclusive, while expired or independent meetings cannot send',
    (t) async {
      await pump(t, now: end.add(const Duration(hours: 72)));
      await t.tap(find.text('친절해요'));
      await t.pump();
      expect(t.widget<FilledButton>(getButton()).onPressed, isNotNull);
      await t.pumpWidget(const SizedBox());
      await pump(t, now: end.add(const Duration(hours: 72, seconds: 1)));
      expect(find.textContaining('응원 작성 기간이 끝났어요.'), findsOneWidget);
      expect(t.widget<FilledButton>(getButton()).onPressed, isNull);
      await t.pumpWidget(const SizedBox());
      await pump(t, group: false);
      expect(find.text('응원 후기는 동호회 일정에서 보낼 수 있어요.'), findsOneWidget);
      expect(t.widget<FilledButton>(getButton()).onPressed, isNull);
    },
  );

  testWidgets(
    'Large text scrolls all tags and input while bottom action stays reachable',
    (t) async {
      await pump(t, scale: 2);
      t.view.physicalSize = const Size(320, 800);
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('마음이 따뜻해요'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('마음이 따뜻해요'));
      await t.pump();
      expect(t.widget<FilledButton>(getButton()).onPressed, isNotNull);
      await t.tap(getButton());
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'M01 opens the real writer with injected repository and only marks the meeting complete after all recipients',
    (t) async {
      final repo = FakeRepository();
      final meetings = InMemoryMeetingRepository(
        initial: [
          MeetingSnapshot(
            meeting: meeting(),
            participants: 2,
            registration: MeetingRegistration.confirmed,
          ),
        ],
      );
      t.view.physicalSize = const Size(400, 1040);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: MyMeetingsPage(
            repository: meetings,
            today: DateTime(2026, 11, 29),
            initialTab: MyMeetingTab.past,
            encouragementRepository: repo,
            encouragementStore: MemoryEncouragementStore(),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('응원 후기 남기기'));
      await t.pumpAndSettle();
      expect(find.byType(EncouragementPage), findsOneWidget);
      await t.tap(find.text('친절해요'));
      await t.pump();
      await t.tap(getButton());
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('‹ 지난 일정으로'));
      await t.tap(find.text('‹ 지난 일정으로'));
      await t.pumpAndSettle();
      expect(find.text('응원 후기 남기기'), findsOneWidget);
      expect(find.text('후기 작성 완료'), findsNothing);
      await t.tap(find.text('응원 후기 남기기'));
      await t.pumpAndSettle();
      expect(repo.requests, hasLength(1));
      await t.tap(find.text('친절해요'));
      await t.pump();
      await t.tap(getButton());
      await t.pumpAndSettle();
      expect(repo.requests.last.$2['recipient_card_id'], 'card2');
      await t.tap(find.text('‹ 지난 일정으로'));
      await t.pumpAndSettle();
      expect(find.text('후기 작성 완료'), findsOneWidget);
      expect(find.text('응원 후기 남기기'), findsNothing);
    },
  );

  testWidgets('R02 visual layout and recipient drafts', (t) async {
    t.view.physicalSize = const Size(400, 1040);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 32);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPadding);
    final boundary = GlobalKey();
    await t.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        home: RepaintBoundary(
          key: boundary,
          child: EncouragementPage(
            meeting: meeting(),
            repository: FakeRepository(),
            store: MemoryEncouragementStore(),
            now: () => DateTime(2026, 11, 29),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    Future<void> capture(String name) async {
      if (!const bool.fromEnvironment('R02_CAPTURE')) return;
      await t.runAsync(() async {
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final picture = await render.toImage();
        final bytes = await picture.toByteData(format: ui.ImageByteFormat.png);
        await File('build/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
        picture.dispose();
      });
    }

    expect(t.getTopLeft(find.text('‹ 지난 일정으로')), const Offset(24, 48));
    expect(t.getTopLeft(find.text('응원 후기 쓰기')), const Offset(24, 80));
    expect(t.getSize(getButton()), const Size(352, 56));
    await capture('r02');
    await t.tap(find.text('친절해요'));
    await t.enterText(find.byType(TextField), '편하게 이야기해 주셔서 고마웠어요');
    await t.ensureVisible(find.text('김영수'));
    await t.pumpAndSettle();
    await t.tap(find.text('김영수'));
    await t.pump();
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      '편하게 이야기해 주셔서 고마웠어요',
    );
    await t.tap(find.text('박정희'));
    await t.pump();
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    await t.tap(find.text('김영수'));
    await t.pump();
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      '편하게 이야기해 주셔서 고마웠어요',
    );
    await capture('r02-b');
    await t.tap(getButton());
    await t.pumpAndSettle();
    await capture('r02-c');
    expect(find.text('김영수 님에게 응원을 보냈어요'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
