import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/api/api_config.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/meetings/encouragement_inbox.dart';
import 'package:siniear_fe/features/meetings/encouragement_repository.dart';
import 'package:siniear_fe/features/profile/group_card_page.dart';
import 'package:siniear_fe/features/profile/group_card_repository.dart';

Map<String, dynamic> inboxData(Map<String, int> counts) => {
  'items': [],
  'tag_counts': [
    for (final tag in encouragementTags.keys)
      {'tag': tag, 'count': counts[tag] ?? 0},
  ],
  'next_cursor': null,
};

class SummaryInbox extends EncouragementInboxRepository {
  @override
  String account = 'user';
  Map<String, int> counts = {};
  bool fail = false;
  Completer<EncouragementInboxData>? gate;
  @override
  Future<EncouragementInboxData> load(String groupId, {String? cursor}) async {
    if (gate != null && groupId == 'workshop') return gate!.future;
    if (fail) throw const ApiException('요청 실패');
    return EncouragementInboxData(inboxData(counts));
  }
}

void main() {
  void screen(WidgetTester t) {
    t.view.physicalSize = const Size(400, 1360);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
  }

  Future<void> show(WidgetTester t, SummaryInbox inbox) async {
    screen(t);
    await t.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        home: GroupCardPage(
          repository: LocalGroupCardRepository.preview(),
          encouragementInboxRepository: inbox,
        ),
      ),
    );
    // A pending HTTP result keeps a progress indicator active.
    await t.pump();
    await t.pump();
    await t.ensureVisible(
      find.byKey(const ValueKey('group-card-encouragements')),
    );
    await t.pump();
  }

  testWidgets(
    'Actual API totals are zero with no reviews and sum all tag counts after refresh',
    (t) async {
      screen(t);
      final card = LocalGroupCardRepository.preview().cards.first;
      var counts = <String, int>{};
      var reads = 0;
      final api = ApiClient(
        const ApiConfig(
          origin: 'https://example.test',
          userId: 'user',
          seniorId: 'senior',
          token: 'token',
        ),
        client: MockClient((request) async {
          expectSync(request.method, 'GET');
          expectSync(request.headers['Authorization'], 'Bearer token');
          Object data;
          if (request.url.path.endsWith('/encouragements')) {
            reads++;
            data = inboxData(counts);
          } else if (request.url.path.endsWith('/memberships')) {
            data = {
              'items': [
                {
                  'id': card.membershipId,
                  'group_id': card.groupId,
                  'card_id': card.id,
                },
              ],
              'next_cursor': null,
            };
          } else if (request.url.path.endsWith('/titles')) {
            data = {'items': []};
          } else {
            expectSync(request.url.path, '/api/cards/${card.id}');
            data = card.values;
          }
          return http.Response(
            jsonEncode(data),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      addTearDown(api.close);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: GroupCardPage(repository: ApiGroupCardRepository(api)),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('동호회 전체 태그 0개'), findsOneWidget);
      expect(find.text('동호회 전체 태그 9개'), findsNothing);
      expect(reads, 1);
      counts = {'kind': 3, 'fun': 5, 'warmhearted': 4};
      final refresh = t
          .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
          .show();
      await t.pumpAndSettle();
      await refresh;
      expect(reads, 2);
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('group-card-encouragements')),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      expect(find.text('동호회 전체 태그 12개'), findsOneWidget);
      expect(find.text('동호회 전체 태그 3개'), findsNothing);
      expect(reads, 2);
    },
  );

  testWidgets(
    'Loading and failure never claim zero or nine; retry restores the actual count',
    (t) async {
      final inbox = SummaryInbox()..gate = Completer<EncouragementInboxData>();
      await show(t, inbox);
      expect(find.text('받은 태그 불러오는 중'), findsOneWidget);
      expect(find.text('동호회 전체 태그 0개'), findsNothing);
      expect(find.text('동호회 전체 태그 9개'), findsNothing);
      inbox.gate!.completeError(const ApiException('요청 실패'));
      await t.pumpAndSettle();
      expect(find.text('받은 태그 수를 불러오지 못했어요'), findsOneWidget);
      inbox
        ..gate = null
        ..counts = {'kind': 2, 'fun': 3};
      await t.ensureVisible(find.text('받은 태그 수 다시 불러오기'));
      await t.pumpAndSettle();
      await t.tap(find.text('받은 태그 수 다시 불러오기'));
      await t.pumpAndSettle();
      expect(find.text('동호회 전체 태그 5개'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Late counts for a previous group never replace the selected group total',
    (t) async {
      final inbox = SummaryInbox()
        ..gate = Completer<EncouragementInboxData>()
        ..counts = {'kind': 3};
      await show(t, inbox);
      final selector = find.widgetWithText(OutlinedButton, '우리동네 공작소');
      await t.ensureVisible(selector);
      await t.pump();
      await t.tap(selector);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.text('동작구 걷기 동호회').last);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      inbox.gate!.complete(EncouragementInboxData(inboxData({'kind': 99})));
      await t.pumpAndSettle();
      await t.ensureVisible(
        find.byKey(const ValueKey('group-card-encouragements')),
      );
      await t.pumpAndSettle();
      expect(find.text('동호회 전체 태그 3개'), findsOneWidget);
      expect(find.text('동호회 전체 태그 99개'), findsNothing);
    },
  );

  testWidgets('The latest R05 total is reflected on the card when returning', (
    t,
  ) async {
    final inbox = SummaryInbox();
    await show(t, inbox);
    await t.pumpAndSettle();
    expect(find.text('동호회 전체 태그 0개'), findsOneWidget);
    inbox.counts = {'kind': 7};
    await t.tap(find.text('동호회에서 받은 응원'));
    await t.pumpAndSettle();
    expect(find.text('이 동호회에서 받은 태그 7개'), findsOneWidget);
    await t.tap(find.text('내 동호회 명함으로'));
    await t.pumpAndSettle();
    expect(find.text('동호회 전체 태그 7개'), findsOneWidget);
  });

  testWidgets('Counts from the previous account are not displayed', (t) async {
    final inbox = SummaryInbox()..gate = Completer<EncouragementInboxData>();
    await show(t, inbox);
    inbox.account = 'other';
    inbox.gate!.complete(EncouragementInboxData(inboxData({'kind': 8})));
    await t.pumpAndSettle();
    expect(find.text('동호회 전체 태그 8개'), findsNothing);
    expect(find.text('받은 태그 수를 불러오지 못했어요'), findsOneWidget);
  });
}
