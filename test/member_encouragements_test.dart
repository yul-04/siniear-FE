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
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/dev/previews/encouragement_preview.dart';
import 'package:siniear_fe/features/meetings/encouragement_inbox.dart';
import 'package:siniear_fe/features/meetings/member_encouragements.dart';

const config = ApiConfig(
  origin: 'https://example.test',
  userId: 'user',
  seniorId: 'self',
  token: 'token',
);
http.Response json(Object data, [int status = 200]) => http.Response(
  jsonEncode(data),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

class Members extends MemberEncouragementRepository {
  @override
  String account = 'user';
  @override
  String get currentSeniorId => 'self';
  final calls = <(String, String?)>[];
  final inboxes = <String, CountingInbox>{};
  bool fail = false;
  Completer<EncouragementMemberPage>? gate;
  @override
  Future<EncouragementMemberPage> members(
    String groupId, {
    String? cursor,
  }) async {
    calls.add((groupId, cursor));
    if (gate != null && groupId == 'old') return gate!.future;
    if (fail) {
      throw const ApiException(
        '조회 권한 없음',
        status: 403,
        code: 'MEMBERSHIP_REQUIRED',
      );
    }
    return EncouragementMemberPage([
      const EncouragementMember('self', '내 이름'),
      if (cursor == null)
        const EncouragementMember('first', '동네이웃')
      else
        const EncouragementMember('second', '동네이웃'),
    ], cursor == null ? 'next' : null);
  }

  @override
  CountingInbox inbox(String seniorId) => inboxes.putIfAbsent(
    seniorId,
    () => CountingInbox(empty: seniorId == 'second'),
  );
}

class CountingInbox extends PreviewEncouragementInboxRepository {
  CountingInbox({super.empty}) : super(member: true);
  final calls = <(String, String?)>[];
  @override
  Future<EncouragementInboxData> load(String groupId, {String? cursor}) {
    calls.add((groupId, cursor));
    return super.load(groupId, cursor: cursor);
  }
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
        ['IBMPlexSansKR-Regular.ttf', 'IBMPlexSansKR-Light.ttf'],
      ),
    ]) {
      final loader = FontLoader(family);
      for (final file in files) {
        loader.addFont(rootBundle.load('assets/fonts/$file'));
      }
      await loader.load();
    }
  });
  void screen(WidgetTester t, [Size size = const Size(400, 1040)]) {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 32);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPadding);
  }

  test(
    'Member lookup and inbox use senior_id, bearer, group and independent cursor scopes',
    () async {
      final paths = <String>[];
      final api = ApiClient(
        config,
        client: MockClient((request) async {
          paths.add(request.url.path);
          expect(request.headers['Authorization'], 'Bearer token');
          expect(
            request.url.queryParameters['cursor'],
            paths.length == 1 ? 'members-next' : 'inbox-next',
          );
          if (request.url.path.endsWith('/members')) {
            return json({
              'items': [
                {'senior_id': 'senior-peer', 'nickname': '김영수'},
              ],
              'next_cursor': null,
            });
          }
          return json({
            'items': [],
            'tag_counts': [
              for (final tag
                  in (await PreviewEncouragementInboxRepository().load(
                    'g',
                  )).counts.entries)
                {'tag': tag.key, 'count': 0},
            ],
            'next_cursor': null,
          });
        }),
      );
      addTearDown(api.close);
      final repo = ApiMemberEncouragementRepository(api);
      final members = await repo.members('group', cursor: 'members-next');
      await repo
          .inbox(members.items.single.seniorId)
          .load('group', cursor: 'inbox-next');
      expect(paths, [
        '/api/groups/group/members',
        '/api/groups/group/members/senior-peer/encouragements',
      ]);
    },
  );

  test('Account changes and malformed member responses are rejected', () async {
    var current = config;
    final api = ApiClient(
      config,
      configProvider: () => current,
      client: MockClient((request) async {
        current = config.copyWith(userId: 'other');
        return json({
          'items': [
            {'senior_id': 'peer', 'nickname': 'peer'},
          ],
        });
      }),
    );
    addTearDown(api.close);
    await expectLater(
      ApiMemberEncouragementRepository(api).members('group'),
      throwsA(isA<ApiException>()),
    );
    final malformed = ApiClient(
      config,
      client: MockClient(
        (request) async => json({
          'items': [
            {'nickname': 'missing-id'},
          ],
        }),
      ),
    );
    addTearDown(malformed.close);
    await expectLater(
      ApiMemberEncouragementRepository(malformed).members('group'),
      throwsA(isA<ApiException>()),
    );
  });

  testWidgets(
    'Same nicknames never join cards or inboxes; explicit ID selection opens R07/R07-B and returns to the book',
    (t) async {
      screen(t);
      final repo = Members();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          routes: {'/card-book': (_) => const Scaffold(body: Text('명함첩 도착'))},
          home: MemberEncouragementsPage(
            groupId: 'group',
            groupName: '걷기 동호회',
            repository: repo,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('내 이름'), findsNothing);
      await t.tap(find.text('회원 더 보기'));
      await t.pumpAndSettle();
      expect(repo.calls, [('group', null), ('group', 'next')]);
      await t.tap(find.byKey(const ValueKey('encouragement-member-first')));
      await t.pumpAndSettle();
      expect(repo.inboxes['first']!.calls, [('group', null)]);
      expect(find.text('동네이웃 님의 응원'), findsOneWidget);
      expect(find.text('이 동호회에서 받은 태그 27개'), findsOneWidget);
      final card = t.widget<SiniearGroupCard>(find.byType(SiniearGroupCard));
      expect(card.membership, isEmpty);
      expect(card.activityTitle, isEmpty);
      expect(card.showAvatar, isFalse);
      Navigator.of(t.element(find.byType(EncouragementInboxPage))).pop();
      await t.pumpAndSettle();
      await t.tap(find.text('회원 더 보기'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('encouragement-member-second')));
      await t.pumpAndSettle();
      expect(repo.inboxes['second']!.calls, [('group', null)]);
      expect(find.text('아직 받은 응원이 없어요'), findsOneWidget);
      expect(find.text('이 동호회에서 받은 태그 27개'), findsNothing);
      await t.tap(find.text('명함첩으로'));
      await t.pumpAndSettle();
      expect(find.text('명함첩 도착'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Member failures never become an empty inbox and switching groups ignores late previous results',
    (t) async {
      screen(t);
      final repo = Members()..gate = Completer<EncouragementMemberPage>();
      Widget app(String group) => MaterialApp(
        theme: SiniearTheme.light,
        home: MemberEncouragementsPage(
          groupId: group,
          groupName: group,
          repository: repo,
        ),
      );
      await t.pumpWidget(app('old'));
      await t.pump();
      await t.pumpWidget(app('new'));
      await t.pumpAndSettle();
      repo.gate!.complete(
        const EncouragementMemberPage([
          EncouragementMember('old-peer', '이전 회원'),
        ], null),
      );
      await t.pumpAndSettle();
      expect(find.text('이전 회원'), findsNothing);
      expect(find.text('동네이웃'), findsOneWidget);
      repo.fail = true;
      final refresh = t
          .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
          .show();
      await t.pumpAndSettle();
      await refresh;
      expect(find.text('조회 권한 없음'), findsOneWidget);
      expect(find.text('아직 받은 응원이 없어요'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  for (final empty in [false, true]) {
    testWidgets(
      '${empty ? 'R07-B' : 'R07'} renders the target layout and adapts to large text',
      (t) async {
        screen(t, Size(400, empty ? 1040 : 1327));
        final key = GlobalKey();
        await t.pumpWidget(
          MaterialApp(
            theme: SiniearTheme.light,
            home: RepaintBoundary(
              key: key,
              child: memberEncouragementPreview(empty: empty),
            ),
          ),
        );
        await t.pumpAndSettle();
        await t.runAsync(
          () => precacheImage(
            const AssetImage('assets/cards/card-avatar.png'),
            t.element(find.byType(EncouragementInboxPage)),
          ),
        );
        await t.pumpAndSettle();
        expect(t.getTopLeft(find.text('김영수 님의 응원')), const Offset(24, 80));
        expect(
          t.getTopLeft(find.byType(SiniearGroupCard)),
          const Offset(24, 152),
        );
        expect(t.getSize(find.byType(SiniearGroupCard)), const Size(352, 200));
        expect(
          t.getSize(find.widgetWithText(OutlinedButton, '명함첩으로')),
          const Size(352, 56),
        );
        if (empty) {
          expect(find.text('아직 받은 응원이 없어요'), findsOneWidget);
          expect(find.text('받은 응원 태그'), findsNothing);
        } else {
          expect(find.text('이 동호회에서 받은 태그 27개'), findsOneWidget);
        }
        if (const bool.fromEnvironment('R07_CAPTURE')) {
          await t.runAsync(() async {
            final render =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final pic = await render.toImage();
            final bytes = await pic.toByteData(format: ui.ImageByteFormat.png);
            await File(
              'build/${empty ? 'r07-b' : 'r07'}.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            pic.dispose();
          });
        }
        t.view.physicalSize = const Size(320, 800);
        await t.pumpWidget(
          MaterialApp(
            theme: SiniearTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: memberEncouragementPreview(empty: empty),
          ),
        );
        await t.pumpAndSettle();
        await t.scrollUntilVisible(
          find.text(empty ? '아직 받은 응원이 없어요' : '받은 응원 문구'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      },
    );
  }
}
