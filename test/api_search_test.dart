import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart' hide SearchController;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/api/api_config.dart';
import 'package:siniear_fe/api/api_meeting_repository.dart';
import 'package:siniear_fe/api/api_search.dart';
import 'package:siniear_fe/api/api_search_page.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/profile/group_card_repository.dart';

const config = ApiConfig(
  origin: 'https://example.test',
  token: 'token',
  userId: 'u',
  seniorId: 's',
);
http.Response response(Object json, [int status = 200]) => http.Response(
  jsonEncode(json),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
Map<String, dynamic> page({
  List<Map<String, dynamic>> items = const [],
  String? cursor,
  int total = 7,
}) => {
  'items': items,
  'next_cursor': cursor,
  'total_count': total,
  'regions': [
    {'region_code': '11590', 'name': '서울특별시 동작구'},
    {'region_code': '11620', 'name': '서울특별시 관악구'},
  ],
};
Map<String, dynamic> club(String id) => {
  'id': id,
  'name': '주말 그림 모임',
  'description': '함께 그림을 그려요',
  'region_code': '1162010200',
  'interests': ['취미'],
  'member_count': 3,
  'my_membership_status': 'none',
};
Future<void> flush() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  setUpAll(() async {
    final font = FontLoader('Noto Sans KR');
    for (final w in ['Regular', 'Medium', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/NotoSansKR-$w.otf'));
    }
    await font.load();
  });
  test(
    'Search uses the new authenticated GET, encodes once, and retains metadata',
    () async {
      final calls = <http.Request>[];
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          calls.add(r);
          return response(page());
        }),
      );
      addTearDown(api.close);
      final repo = ApiSearchRepository(api);
      final result = await repo.search(
        SearchKind.groups,
        keyword: '동작구 그림',
        category: 'hobby',
        cursor: 'a+b/=',
      );
      expect(calls.single.method, 'GET');
      expect(calls.single.bodyBytes, isEmpty);
      expect(calls.single.headers['Authorization'], 'Bearer token');
      expect(calls.single.url.path, '/api/search/groups');
      expect(calls.single.url.queryParameters, {
        'keyword': '동작구 그림',
        'category': 'hobby',
        'cursor': 'a+b/=',
        'limit': '20',
      });
      expect(result.totalCount, 7);
      expect(result.regionName('1162010200'), '서울특별시 관악구');
      await repo.search(SearchKind.meetings);
      expect(calls.last.url.queryParameters, {'limit': '20'});
    },
  );
  test('A late query cannot replace newer search results', () async {
    final old = Completer<http.Response>();
    final api = ApiClient(
      config,
      client: MockClient(
        (r) => r.url.queryParameters['keyword'] == 'old'
            ? old.future
            : Future.value(
                response(
                  page(
                    items: [
                      {'id': 'new'},
                    ],
                  ),
                ),
              ),
      ),
    );
    addTearDown(api.close);
    final state = SearchController(ApiSearchRepository(api));
    addTearDown(state.dispose);
    state.change(keyword: 'old');
    await flush();
    state.change(keyword: 'new');
    await flush();
    expect(state.items.single['id'], 'new');
    old.complete(
      response(
        page(
          items: [
            {'id': 'old'},
          ],
        ),
      ),
    );
    await flush();
    expect(state.items.single['id'], 'new');
    expect(state.loading, isFalse);
  });
  test(
    'Paging appends IDs once and a new tab/filter discards its previous cursor',
    () async {
      final calls = <http.Request>[];
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          calls.add(r);
          return response(
            r.url.queryParameters['cursor'] == null
                ? page(
                    items: [
                      {'id': 'one'},
                    ],
                    cursor: 'next',
                  )
                : page(
                    items: [
                      {'id': 'one'},
                      {'id': 'two'},
                    ],
                  ),
          );
        }),
      );
      addTearDown(api.close);
      final state = SearchController(ApiSearchRepository(api));
      addTearDown(state.dispose);
      await state.refresh();
      await state.more();
      expect(state.items.map((r) => r['id']), ['one', 'two']);
      expect(state.page!.totalCount, 7);
      state.change(
        kind: SearchKind.groups,
        category: 'walk',
        changeCategory: true,
      );
      await flush();
      expect(calls.last.url.path, '/api/search/groups');
      expect(calls.last.url.queryParameters.containsKey('cursor'), isFalse);
      expect(state.items.map((r) => r['id']), ['one']);
    },
  );
  test(
    'INVALID_CURSOR restarts the same query once from the first page',
    () async {
      final cursors = <String?>[];
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          final cursor = r.url.queryParameters['cursor'];
          cursors.add(cursor);
          expect(r.url.queryParameters['keyword'], '산책');
          return cursor == null
              ? response(
                  page(
                    items: [
                      {'id': 'one'},
                    ],
                    cursor: 'expired',
                  ),
                )
              : response({
                  'error': {'code': 'INVALID_CURSOR', 'message': 'expired'},
                }, 422);
        }),
      );
      addTearDown(api.close);
      final state = SearchController(ApiSearchRepository(api));
      addTearDown(state.dispose);
      state.change(keyword: '산책');
      await flush();
      await state.more();
      expect(cursors, [null, 'expired', null]);
      expect(state.error, isNull);
      expect(state.items.single['id'], 'one');
    },
  );
  test(
    'A paging failure preserves results and a cyclic cursor cannot append again',
    () async {
      var fail = false;
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          if (fail) {
            return response({
              'error': {'code': 'ERROR', 'message': '다시 시도'},
            }, 500);
          }
          return response(
            page(
              items: [
                {'id': 'one'},
              ],
              cursor: 'same',
            ),
          );
        }),
      );
      addTearDown(api.close);
      final state = SearchController(ApiSearchRepository(api));
      addTearDown(state.dispose);
      await state.refresh();
      fail = true;
      await state.more();
      expect(state.items.single['id'], 'one');
      expect(state.error?.status, 500);
      fail = false;
      await state.more();
      expect(state.error, isNotNull);
      expect(state.items, hasLength(1));
    },
  );
  test('A response from another login is discarded', () async {
    var active = config;
    final pending = Completer<http.Response>();
    final api = ApiClient(
      config,
      configProvider: () => active,
      client: MockClient((_) => pending.future),
    );
    addTearDown(api.close);
    final state = SearchController(ApiSearchRepository(api));
    addTearDown(state.dispose);
    final request = state.refresh();
    await flush();
    active = const ApiConfig(
      origin: 'https://example.test',
      token: 'other',
      userId: 'other',
      seniorId: 'other',
    );
    pending.complete(
      response(
        page(
          items: [
            {'id': 'private'},
          ],
        ),
      ),
    );
    await request;
    expect(state.items, isEmpty);
  });
  testWidgets(
    'Search shows server count and actual card region, then sends category and tab',
    (t) async {
      t.view.physicalSize = const Size(400, 1200);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final calls = <http.Request>[];
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          calls.add(r);
          return response(page(items: [club('g')]));
        }),
      );
      addTearDown(api.close);
      final repo = ApiMeetingRepository(api);
      addTearDown(repo.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ApiSearchPage(repository: repo, initialKind: SearchKind.groups),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('검색 결과 7개'), findsOneWidget);
      expect(find.text('서울특별시 동작구 주변'), findsOneWidget);
      expect(find.textContaining('취미 · 서울특별시 관악구'), findsOneWidget);
      await t.enterText(find.byType(TextField), '동작구 그림');
      await t.pump(const Duration(milliseconds: 350));
      await t.pumpAndSettle();
      expect(calls.last.url.queryParameters['keyword'], '동작구 그림');
      await t.tap(find.widgetWithText(OutlinedButton, '취미'));
      await t.pumpAndSettle();
      expect(calls.last.url.queryParameters['category'], 'hobby');
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Ambiguous and absent regions are actionable errors, not empty results',
    (t) async {
      var code = 'AMBIGUOUS_REGION';
      final api = ApiClient(
        config,
        client: MockClient(
          (_) async => response({
            'error': {'code': code, 'message': '지역 확인'},
          }, 422),
        ),
      );
      addTearDown(api.close);
      final repo = ApiMeetingRepository(api);
      addTearDown(repo.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ApiSearchPage(repository: repo),
        ),
      );
      await t.pumpAndSettle();
      expect(find.textContaining('부산 중구'), findsOneWidget);
      expect(find.text('검색 조건에 맞는 모임이 없어요.'), findsNothing);
      code = 'SEARCH_REGION_REQUIRED';
      await t.tap(find.text('다시 시도'));
      await t.pumpAndSettle();
      expect(find.text('검색창에 찾을 시·군·구를 입력해 주세요.'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  test(
    'Title tier is decoded from API and kept when selecting a local representative',
    () async {
      final sample = LocalGroupCardRepository.preview().cards.first;
      final api = ApiClient(
        config,
        client: MockClient(
          (_) async => response({
            'items': [
              {'id': 'award', 'label': '프로참석러', 'tier': 'diamond'},
            ],
          }),
        ),
      );
      addTearDown(api.close);
      final title = (await ApiGroupCardRepository(api).titles(sample)).single;
      expect(title.tier, TitleTier.diamond);
      expect(title.label, '프로참석러');
      expect(title.displayLabel, '프로참석러 | 다이아몬드');
      final repo = LocalGroupCardRepository(
        cards: [sample],
        awardedTitles: {
          sample.membershipId: [title],
        },
      );
      final saved = await repo.save(sample, {'selected_title_id': 'award'});
      expect(saved.selectedTitleTier, TitleTier.diamond);
      expect(saved.text('title'), '프로참석러');
      expect(saved.title.label, '프로참석러');
      expect(saved.title.tier, TitleTier.diamond);
      expect(() => TitleTier.decode('unknown'), throwsA(isA<ApiException>()));
    },
  );
  testWidgets(
    'Search opens fresh group membership status and does not request private schedules while pending',
    (t) async {
      t.view.physicalSize = const Size(400, 1200);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final calls = <String>[];
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          calls.add(r.url.path);
          if (r.url.path == '/api/search/groups') {
            return response(page(items: [club('g')]));
          }
          if (r.url.path == '/api/groups/g') {
            return response({...club('g'), 'my_membership_status': 'pending'});
          }
          throw StateError('Unexpected request: ${r.url}');
        }),
      );
      addTearDown(api.close);
      final repo = ApiMeetingRepository(api);
      addTearDown(repo.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ApiSearchPage(repository: repo, initialKind: SearchKind.groups),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('주말 그림 모임'));
      await t.pumpAndSettle();
      expect(find.text('가입 승인 대기 중'), findsOneWidget);
      expect(calls, ['/api/search/groups', '/api/groups/g']);
      expect(repo.group('g')?['my_membership_status'], 'pending');
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Search remains usable on a narrow phone with large text', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final api = ApiClient(
      config,
      client: MockClient((_) async => response(page(items: [club('g')]))),
    );
    addTearDown(api.close);
    final repo = ApiMeetingRepository(api);
    addTearDown(repo.dispose);
    await t.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        builder: (_, child) => MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 700),
            textScaler: TextScaler.linear(2),
          ),
          child: child!,
        ),
        home: ApiSearchPage(repository: repo, initialKind: SearchKind.groups),
      ),
    );
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('검색 결과 7개'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    expect(find.text('검색 결과 7개').hitTestable(), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
