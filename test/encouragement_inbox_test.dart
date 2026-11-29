import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/api/api_config.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/features/meetings/encouragement_inbox.dart';
import 'package:siniear_fe/features/meetings/encouragement_repository.dart';
import 'package:siniear_fe/features/profile/group_card_page.dart';
import 'package:siniear_fe/features/profile/group_card_repository.dart';

const config = ApiConfig(
  origin: 'https://example.test',
  userId: 'user',
  seniorId: 'senior',
  token: 'token',
);
Map<String, dynamic> payload({String? cursor, String? id, int kindCount = 2}) =>
    {
      'items': [
        if (id != null)
          {
            'id': id,
            'tags': ['kind'],
            'text': '$id 응원 문구',
            'created_at': '2026-11-29T23:00:00Z',
          },
      ],
      'tag_counts': [
        for (final tag in encouragementTags.keys)
          {'tag': tag, 'count': tag == 'kind' ? kindCount : 0},
      ],
      'next_cursor': cursor,
    };
http.Response json(Object data, [int status = 200]) => http.Response(
  jsonEncode(data),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

class FakeInbox extends EncouragementInboxRepository {
  @override
  String account = 'user';
  final calls = <(String, String?)>[];
  bool fail = false, empty = false;
  @override
  Future<EncouragementInboxData> load(String groupId, {String? cursor}) async {
    calls.add((groupId, cursor));
    if (fail) throw const ApiException('수신함 조회 실패');
    return EncouragementInboxData(
      payload(
        id: empty
            ? null
            : cursor == null
            ? '첫 번째'
            : '두 번째',
        cursor: empty || cursor != null ? null : 'next',
        kindCount: empty ? 0 : 2,
      ),
    );
  }
}

void screen(WidgetTester t, {double scale = 1}) {
  t.view.physicalSize = const Size(400, 1040);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

void main() {
  test(
    'Own inbox GET carries bearer and cursor and validates all nine totals',
    () async {
      final api = ApiClient(
        config,
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/api/groups/walking/me/encouragements');
          expect(request.url.queryParameters, {
            'limit': '20',
            'cursor': 'next',
          });
          expect(request.headers['Authorization'], 'Bearer token');
          return json(payload(id: 'message'));
        }),
      );
      addTearDown(api.close);
      final page = await ApiEncouragementInboxRepository(
        api,
      ).load('walking', cursor: 'next');
      expect(page.counts.length, 9);
      expect(page.counts['kind'], 2);
      expect(page.items.single['text'], 'message 응원 문구');
    },
  );

  test(
    'An account switch rejects the old inbox response and malformed counts do not become zero',
    () async {
      var current = config;
      final api = ApiClient(
        config,
        configProvider: () => current,
        client: MockClient((request) async {
          current = config.copyWith(userId: 'other');
          return json(payload(id: 'message'));
        }),
      );
      addTearDown(api.close);
      await expectLater(
        ApiEncouragementInboxRepository(api).load('walking'),
        throwsA(isA<ApiException>()),
      );
      expect(
        () => EncouragementInboxData({...payload(), 'tag_counts': []}),
        throwsA(isA<ApiException>()),
      );
    },
  );

  for (final group in ['workshop', 'walking']) {
    testWidgets(
      '$group card shows the Figma link between QR and titles, and opens the selected group inbox',
      (t) async {
        screen(t);
        final inbox = FakeInbox();
        await t.pumpWidget(
          MaterialApp(
            theme: SiniearTheme.light,
            home: GroupCardPage(
              repository: LocalGroupCardRepository.preview(),
              initialGroupId: group,
              encouragementInboxRepository: inbox,
            ),
          ),
        );
        await t.pumpAndSettle();
        final link = find.byKey(const ValueKey('group-card-encouragements'));
        await t.ensureVisible(link);
        await t.pumpAndSettle();
        expect(t.getSize(link), const Size(352, 88));
        final qr = find.widgetWithText(SiniearButton, 'QR로 공유');
        expect(t.getTopLeft(link).dy - t.getBottomLeft(qr).dy, 24);
        expect(find.text('동호회 전체 태그 2개'), findsOneWidget);
        final arrow = find.descendant(
          of: link,
          matching: find.byType(SiniearRedesignSvg),
        );
        expect(
          t.widget<SiniearRedesignSvg>(arrow).icon,
          SiniearRedesignIcon.arrow,
        );
        expect(t.getSize(arrow), const Size(24, 24));
        await t.tap(find.text('동호회에서 받은 응원'));
        await t.pumpAndSettle();
        expect(inbox.calls, [(group, null), (group, null)]);
        expect(find.text('이 동호회에서 받은 태그 2개'), findsOneWidget);
        expect(find.text('첫 번째 응원 문구'), findsOneWidget);
        expect(find.text('2026년 11월 30일'), findsOneWidget);
        await t.ensureVisible(find.text('더 보기'));
        await t.pumpAndSettle();
        await t.tap(find.text('더 보기'));
        await t.pumpAndSettle();
        expect(inbox.calls.last, (group, 'next'));
        expect(find.text('이 동호회에서 받은 태그 2개'), findsOneWidget);
        expect(find.text('이 동호회에서 받은 태그 4개'), findsNothing);
        expect(find.text('두 번째 응원 문구'), findsOneWidget);
        await t.tap(find.text('내 동호회 명함으로'));
        await t.pumpAndSettle();
        await t.tap(find.text('동호회에서 받은 응원'));
        await t.pumpAndSettle();
        expect(inbox.calls.last, (group, null));
        expect(find.text('두 번째 응원 문구'), findsNothing);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Inbox errors are distinct from empty data, retry works, and large text remains scrollable',
    (t) async {
      screen(t);
      final inbox = FakeInbox()..fail = true;
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: GroupCardPage(
            repository: LocalGroupCardRepository.preview(),
            encouragementInboxRepository: inbox,
          ),
        ),
      );
      t.view.physicalSize = const Size(320, 800);
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('group-card-encouragements')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('동호회에서 받은 응원'));
      await t.pumpAndSettle();
      expect(find.text('수신함 조회 실패'), findsOneWidget);
      expect(find.text('아직 받은 응원이 없어요'), findsNothing);
      inbox
        ..fail = false
        ..empty = true;
      await t.ensureVisible(find.text('다시 불러오기'));
      await t.pumpAndSettle();
      await t.tap(find.text('다시 불러오기'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('아직 받은 응원이 없어요'),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      await t.pumpAndSettle();
      expect(find.text('아직 받은 응원이 없어요'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
