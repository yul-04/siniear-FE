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
import 'package:siniear_fe/features/card_book/card_book_repository.dart';
import 'package:siniear_fe/features/card_book/card_book_controller.dart';
import 'package:siniear_fe/features/card_book/card_book_page.dart';
import 'package:siniear_fe/features/card_book/received_card_page.dart';
import 'package:siniear_fe/features/card_book/received_card_view.dart';
import 'package:siniear_fe/features/profile/profile_page.dart';
import 'package:siniear_fe/main.dart';

const config = ApiConfig(
  origin: 'https://example.test',
  token: 'token',
  userId: 'u',
  seniorId: 's',
);
http.Response response(Object value, [int status = 200]) => http.Response(
  jsonEncode(value),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
Map<String, dynamic> row(
  String id, {
  String name = '이웃',
  bool favorite = false,
}) => {
  'peer_card': {
    'kind': 'personal',
    'id': id,
    'name': name,
    'template_key': 'default',
    'color_code': '#1D961B',
    'fields': <String, dynamic>{},
  },
  'exchanged_at': '2026-11-24T09:00:00+09:00',
  'exchange_method': null,
  'is_favorite': favorite,
};
Map<String, dynamic> page(
  List<Map<String, dynamic>> items, {
  String? cursor,
  int total = 2,
  int favorites = 1,
}) => {
  'items': items,
  'next_cursor': cursor,
  'total_count': total,
  'favorite_count': favorites,
};
Future<void> flush() async {
  for (var i = 0; i < 6; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void screen(WidgetTester t, [Size size = const Size(400, 1040)]) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 32);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPadding);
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
    ]) {
      final loader = FontLoader(family);
      for (final file in files) {
        loader.addFont(rootBundle.load('assets/fonts/$file'));
      }
      await loader.load();
    }
  });
  for (final preview in ['N06', 'N06-B', 'N07']) {
    final detail = preview == 'N07';
    final favorites = preview == 'N06-B';
    testWidgets(
      '$preview matches Figma and reuses exact card and icon geometry',
      (t) async {
        screen(t);
        final repo = LocalCardBookRepository.preview();
        final key = GlobalKey();
        await t.pumpWidget(
          MaterialApp(
            theme: SiniearTheme.light,
            debugShowCheckedModeBanner: false,
            home: RepaintBoundary(
              key: key,
              child: detail
                  ? ReceivedCardPage(repository: repo, cardId: 'book-tree')
                  : CardBookPage(
                      repository: repo,
                      initialFavoritesOnly: favorites,
                    ),
            ),
          ),
        );
        await t.pumpAndSettle();
        await t.runAsync(
          () => precacheImage(
            const AssetImage('assets/cards/card-avatar.png'),
            t.element(find.byType(Scaffold).first),
          ),
        );
        await t.pumpAndSettle();
        expect(
          t.getSize(find.byType(SiniearPersonalCardFront).first),
          const Size(352, 200),
        );
        expect(
          t.getTopLeft(find.byType(SiniearPersonalCardFront).first),
          Offset(24, detail ? 208 : 336),
        );
        if (detail) {
          expect(
            t.getTopLeft(find.byType(SiniearPersonalCardBack)),
            const Offset(24, 424),
          );
          expect(
            t.getTopLeft(find.widgetWithText(OutlinedButton, '즐겨찾기 해제')),
            const Offset(24, 752),
          );
          expect(
            t
                .widget<SiniearPersonalCardBack>(
                  find.byType(SiniearPersonalCardBack),
                )
                .reserveJobSpace,
            isFalse,
          );
        } else {
          expect(find.text('전체 2'), findsOneWidget);
          expect(find.text('즐겨찾기 1'), findsOneWidget);
          expect(
            find.text(favorites ? '즐겨찾기한 명함 1장' : '받은 명함 2장'),
            findsOneWidget,
          );
          if (favorites) {
            expect(find.text('느린걸음'), findsNothing);
            expect(find.byType(SiniearPersonalCardFront), findsOneWidget);
            final selected = t.widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, '즐겨찾기 1'),
            );
            expect(
              selected.style!.backgroundColor!.resolve({}),
              SiniearColors.tint,
            );
            expect(
              t.getTopLeft(find.text('서로 나눈 명함만 여기에 모여요')),
              const Offset(24, 552),
            );
          }
          expect(t.getTopLeft(find.byType(TextField)), const Offset(24, 144));
          expect(t.getSize(find.byType(TextField)), const Size(352, 56));
        }
        final avatar = find.descendant(
          of: find.byType(SiniearPersonalCardFront).first,
          matching: find.byKey(const ValueKey('card-default-avatar')),
        );
        expect(t.getSize(avatar), const Size(48, 48));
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
              'build/${preview.toLowerCase()}_preview.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
      },
    );
  }
  testWidgets(
    'List star never opens detail and favorite removal updates the current filter counts',
    (t) async {
      screen(t);
      final repo = LocalCardBookRepository.preview();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: CardBookPage(repository: repo),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('즐겨찾기 추가'));
      await t.pumpAndSettle();
      expect(find.byType(ReceivedCardPage), findsNothing);
      expect(find.text('즐겨찾기 2'), findsOneWidget);
      await t.tap(find.widgetWithText(OutlinedButton, '즐겨찾기 2'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('즐겨찾기 해제').first);
      await t.pumpAndSettle();
      expect(find.text('즐겨찾기 1'), findsOneWidget);
      expect(find.text('즐겨찾기한 명함 1장'), findsOneWidget);
      expect(find.text('나무그늘'), findsNothing);
      expect(find.text('느린걸음'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'List opens fresh N07 and a detail favorite change is reflected on return',
    (t) async {
      screen(t);
      final repo = LocalCardBookRepository.preview();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: CardBookPage(repository: repo),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('나무그늘'));
      await t.pumpAndSettle();
      expect(find.text('나무그늘의 명함'), findsOneWidget);
      await t.tap(find.widgetWithText(OutlinedButton, '즐겨찾기 해제'));
      await t.pumpAndSettle();
      expect(find.widgetWithText(OutlinedButton, '즐겨찾기 추가'), findsOneWidget);
      await t.tap(find.text('‹  명함첩으로 돌아가기'));
      await t.pumpAndSettle();
      expect(find.text('즐겨찾기 0'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  test(
    'API list, cursor, count and favorite payload follow the supplied contract',
    () async {
      final calls = <http.Request>[];
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          calls.add(r);
          expect(r.headers['Authorization'], 'Bearer token');
          if (r.method == 'PUT') return response({'is_favorite': true});
          if (r.url.path.endsWith('/one')) return response(row('one'));
          return response(
            page([row('one')], cursor: 'next+/', total: 9, favorites: 4),
          );
        }),
      );
      addTearDown(api.close);
      final repo = ApiCardBookRepository(api);
      final data = await repo.list(
        keyword: '동작구 이웃',
        favoritesOnly: true,
        cursor: 'a+b/=',
      );
      expect(data.total, 9);
      expect(data.favorites, 4);
      expect(calls.single.url.path, '/api/me/card-book');
      expect(calls.single.url.queryParameters, {
        'keyword': '동작구 이웃',
        'favorite_only': 'true',
        'limit': '20',
        'cursor': 'a+b/=',
      });
      expect(calls.single.bodyBytes, isEmpty);
      expect((await repo.read('one')).card.id, 'one');
      expect(await repo.favorite('one', true), isTrue);
      expect(calls.last.url.path, '/api/me/card-book/one/favorite');
      expect(jsonDecode(calls.last.body), {'is_favorite': true});
    },
  );
  test(
    'A late query is discarded, pages deduplicate, and an expired cursor restarts the same filter',
    () async {
      final delayed = Completer<http.Response>();
      final calls = <http.Request>[];
      var invalid = false;
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          calls.add(r);
          final q = r.url.queryParameters;
          if (q['keyword'] == 'old') return delayed.future;
          if (q.containsKey('cursor') && invalid) {
            return response({
              'error': {'code': 'INVALID_CURSOR', 'message': 'expired'},
            }, 422);
          }
          return response(
            q.containsKey('cursor')
                ? page([row('new'), row('two')])
                : page([row('new')], cursor: 'next'),
          );
        }),
      );
      addTearDown(api.close);
      final book = CardBookController(ApiCardBookRepository(api));
      addTearDown(book.dispose);
      book.keyword = 'old';
      final old = book.refresh();
      await flush();
      book.keyword = 'new';
      await book.refresh();
      delayed.complete(response(page([row('old')])));
      await old;
      expect(book.items.single.card.id, 'new');
      await book.more();
      expect(book.items.map((i) => i.card.id), ['new', 'two']);
      await book.filter(true);
      invalid = true;
      await book.more();
      expect(calls.last.url.queryParameters['favorite_only'], 'true');
      expect(calls.last.url.queryParameters['keyword'], 'new');
      expect(calls.last.url.queryParameters.containsKey('cursor'), isFalse);
      expect(book.error, isNull);
    },
  );
  testWidgets(
    'Only public fields are rendered and revoked access clears the peer card',
    (t) async {
      screen(t);
      var revoked = false;
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          if (revoked) {
            return response({
              'error': {'code': 'NOT_FOUND', 'message': 'revoked'},
            }, 404);
          }
          final data = row('peer');
          (data['peer_card'] as Map)['intro'] = 'PRIVATE INTRO';
          (data['peer_card'] as Map)['role'] = 'PRIVATE ROLE';
          return response(data);
        }),
      );
      addTearDown(api.close);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ReceivedCardPage(
            repository: ApiCardBookRepository(api),
            cardId: 'peer',
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.textContaining('PRIVATE'), findsNothing);
      expect(
        t
            .widget<SiniearPersonalCardFront>(
              find.byType(SiniearPersonalCardFront),
            )
            .headline,
        isEmpty,
      );
      expect(
        t
            .widget<SiniearPersonalCardFront>(
              find.byType(SiniearPersonalCardFront),
            )
            .showAvatar,
        isFalse,
      );
      revoked = true;
      await t.tap(find.widgetWithText(OutlinedButton, '즐겨찾기 추가'));
      await t.pumpAndSettle();
      expect(find.byType(ReceivedCardView), findsNothing);
      expect(find.text('더 이상 열람할 수 없는 명함이에요.'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  test(
    'Peer photos use the authenticated card endpoint and no private profile fallback',
    () async {
      final calls = <String>[];
      final bytes = (await rootBundle.load(
        'assets/cards/card-avatar.png',
      )).buffer.asUint8List();
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          calls.add(r.url.path);
          expect(r.headers['Authorization'], 'Bearer token');
          return http.Response.bytes(
            bytes,
            200,
            headers: {'content-type': 'image/jpeg'},
          );
        }),
      );
      addTearDown(api.close);
      final repo = ApiCardBookRepository(api);
      final private = ReceivedCard(
        (row('peer')['peer_card'] as Map).cast<String, dynamic>(),
      );
      expect(await repo.photo(private), isNull);
      expect(calls, isEmpty);
      final visible = ReceivedCard({
        ...private.values,
        'fields': {'photo_url': 'https://untrusted.example/photo'},
      });
      expect(await repo.photo(visible), bytes);
      expect(calls, ['/api/cards/peer/photo']);
    },
  );
  testWidgets(
    'App navigation opens N06 from home and profile, and N07 back keeps the book route',
    (t) async {
      screen(t);
      final repo = LocalCardBookRepository.preview();
      await t.pumpWidget(
        SiniearApp(showMemberHome: true, cardBookRepository: repo),
      );
      await t.pumpAndSettle();
      await t.tap(
        find.descendant(
          of: find.byType(SiniearProfileNavigation),
          matching: find.text('명함첩'),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(CardBookPage), findsOneWidget);
      await t.tap(find.text('나무그늘'));
      await t.pumpAndSettle();
      await t.tap(find.text('‹  명함첩으로 돌아가기'));
      await t.pumpAndSettle();
      expect(find.byType(CardBookPage), findsOneWidget);
      await t.tap(find.text('내 프로필'));
      await t.pumpAndSettle();
      expect(find.byType(ProfilePage), findsOneWidget);
      await t.tap(
        find.descendant(
          of: find.byType(SiniearProfileNavigation),
          matching: find.text('명함첩'),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(CardBookPage), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Both book and detail work on a narrow screen with 2x text', (
    t,
  ) async {
    screen(t, const Size(320, 700));
    final repo = LocalCardBookRepository.preview();
    for (final detail in [false, true]) {
      await t.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: SiniearTheme.light,
          builder: (_, child) => MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 700),
              textScaler: TextScaler.linear(2),
            ),
            child: child!,
          ),
          home: detail
              ? ReceivedCardPage(repository: repo, cardId: 'book-tree')
              : CardBookPage(repository: repo),
        ),
      );
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.byWidgetPredicate(
          (w) => w is SiniearPersonalCardFront && w.displayName == '나무그늘',
        ),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(t.takeException(), isNull);
    }
  });
  test(
    'Favorite failure preserves the known state and repeats an explicit assignment, not a blind toggle',
    () async {
      final writes = <Object>[];
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          if (r.method == 'PUT') {
            writes.add(jsonDecode(r.body));
            return response({
              'error': {'code': 'BUSY', 'message': '다시 시도해 주세요.'},
            }, 503);
          }
          return response(page([row('one')], total: 1, favorites: 0));
        }),
      );
      addTearDown(api.close);
      final book = CardBookController(ApiCardBookRepository(api));
      addTearDown(book.dispose);
      await book.refresh();
      await book.favorite(book.items.single, true);
      expect(book.items.single.favorite, isFalse);
      expect(book.page!.favorites, 0);
      expect(book.actionError, isNotNull);
      await book.favorite(book.items.single, true);
      expect(writes, [
        {'is_favorite': true},
        {'is_favorite': true},
      ]);
    },
  );
  testWidgets('A fetch failure is distinct from an empty book', (t) async {
    screen(t);
    var fail = true;
    final api = ApiClient(
      config,
      client: MockClient(
        (r) async => fail
            ? response({
                'error': {'code': 'ERROR', 'message': '명함첩 조회 실패'},
              }, 500)
            : response(page([], total: 0, favorites: 0)),
      ),
    );
    addTearDown(api.close);
    await t.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        home: CardBookPage(repository: ApiCardBookRepository(api)),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('명함첩 조회 실패'), findsOneWidget);
    expect(find.text('아직 조건에 맞는 명함이 없어요.'), findsNothing);
    fail = false;
    await t.tap(find.text('다시 불러오기'));
    await t.pumpAndSettle();
    expect(find.text('아직 조건에 맞는 명함이 없어요.'), findsOneWidget);
    expect(find.text('전체 0'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
