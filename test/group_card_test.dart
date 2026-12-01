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
import 'package:siniear_fe/features/profile/group_card_page.dart';
import 'package:siniear_fe/features/profile/group_card_edit_page.dart';
import 'package:siniear_fe/features/profile/profile_appearance_page.dart';
import 'package:siniear_fe/features/profile/group_card_repository.dart';
import 'package:siniear_fe/features/profile/profile_page.dart';
import 'package:siniear_fe/features/profile/personal_card_page.dart';
import 'package:siniear_fe/features/home/member_home_page.dart';
import 'package:siniear_fe/features/meetings/encouragement_repository.dart'
    show encouragementTags;
import 'package:siniear_fe/app.dart';

class DelayedTitles extends LocalGroupCardRepository {
  DelayedTitles() : super(cards: LocalGroupCardRepository.preview().cards);
  final first = Completer<List<GroupCardTitle>>();
  @override
  Future<List<GroupCardTitle>> titles(GroupCardData card) =>
      card.groupId == 'workshop'
      ? first.future
      : Future.value([const GroupCardTitle('new', '새 모임 칭호')]);
}

class FailingGroups extends LocalGroupCardRepository {
  bool fail = true;
  @override
  Future<List<GroupCardData>> load() async {
    if (fail) throw const ApiException('소속 조회 실패');
    return [];
  }
}

void screen(WidgetTester t, [Size size = const Size(400, 1360)]) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.view.padding = const FakeViewPadding(top: 32);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetPadding);
}

void main() {
  for (final (group, label) in [
    ('workshop', '내 프로필로 돌아가기'),
    ('walking', '‹  내 프로필로 돌아가기'),
  ]) {
    testWidgets(
      'Direct $group entry returns to N01 through $label instead of home',
      (t) async {
        screen(t);
        final repo = LocalGroupCardRepository.preview();
        await t.pumpWidget(SiniearApp(groupCardRepository: repo));
        await t.pumpAndSettle();
        Navigator.of(t.element(find.byType(MemberHomePage))).push<void>(
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: '/group-card'),
            builder: (_) =>
                GroupCardPage(repository: repo, initialGroupId: group),
          ),
        );
        await t.pumpAndSettle();
        await t.tap(find.text(label));
        await t.pumpAndSettle();
        expect(find.byType(ProfilePage), findsOneWidget);
        expect(find.byType(GroupCardPage), findsNothing);
        expect(find.byType(MemberHomePage), findsNothing);
        await t.tap(find.text('홈'));
        await t.pumpAndSettle();
        expect(find.byType(MemberHomePage), findsOneWidget);
        expect(
          Navigator.of(t.element(find.byType(MemberHomePage))).canPop(),
          isFalse,
        );
      },
    );
  }
  testWidgets(
    'Returning from a group card reuses the N01 route already below it',
    (t) async {
      screen(t);
      await t.pumpWidget(
        SiniearApp(groupCardRepository: LocalGroupCardRepository.preview()),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('내 프로필'));
      await t.pumpAndSettle();
      final original = t.element(find.byType(ProfilePage));
      await t.scrollUntilVisible(
        find.text('모임 소속 명함'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('모임 소속 명함'));
      await t.pumpAndSettle();
      await t.tap(find.text('내 프로필로 돌아가기'));
      await t.pumpAndSettle();
      expect(t.element(find.byType(ProfilePage)), same(original));
      await Navigator.of(t.element(find.byType(ProfilePage))).maybePop();
      await t.pumpAndSettle();
      expect(find.byType(MemberHomePage), findsOneWidget);
    },
  );
  setUpAll(() async {
    final icons = FontLoader('MaterialIcons');
    icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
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
      for (final f in files) {
        loader.addFont(rootBundle.load('assets/fonts/$f'));
      }
      await loader.load();
    }
  });
  for (final (id, code) in [('workshop', 'n04'), ('walking', 'n08')]) {
    testWidgets(
      '$code uses shared Figma layout with the selected group badge',
      (t) async {
        screen(t);
        final key = GlobalKey();
        await t.pumpWidget(
          MaterialApp(
            theme: SiniearTheme.light,
            home: RepaintBoundary(
              key: key,
              child: GroupCardPage(
                repository: LocalGroupCardRepository.preview(),
                initialGroupId: id,
                now: () => DateTime(2026, 11, 27),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        await t.runAsync(
          () => precacheImage(
            const AssetImage('assets/cards/card-avatar.png'),
            t.element(find.byType(GroupCardPage)),
          ),
        );
        await t.pumpAndSettle();
        final card = t.widget<SiniearGroupCard>(find.byType(SiniearGroupCard));
        expect(card.group, id == 'walking' ? '동작구 걷기 동호회' : '우리동네 공작소');
        expect(card.badge != null, id == 'walking');
        expect(
          t.getTopLeft(find.byType(SiniearGroupCard)),
          const Offset(24, 304),
        );
        expect(t.getSize(find.byType(SiniearGroupCard)), const Size(352, 200));
        expect(t.getTopLeft(find.byType(SiniearGroupCardBack)).dy, 528);
        expect(
          t.getTopLeft(find.byKey(const ValueKey('group-card-titles'))).dy,
          1024,
        );
        expect(
          t.getSize(find.byKey(const ValueKey('group-card-titles'))),
          const Size(352, 256),
        );
        expect(
          t.getTopLeft(find.widgetWithText(FilledButton, '내 프로필로 돌아가기')).dy,
          1288,
        );
        expect(find.text('선택됨'), findsOneWidget);
        expect(
          t.getSize(find.byKey(const ValueKey('card-default-avatar'))),
          const Size(48, 48),
        );
        expect(t.takeException(), isNull);
        if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
          await t.runAsync(() async {
            final b =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await b.toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await File(
              'build/${code}_preview.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
      },
    );
  }
  testWidgets(
    'Changing group ignores a late title response from the previous membership',
    (t) async {
      screen(t);
      final repo = DelayedTitles();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: GroupCardPage(repository: repo),
        ),
      );
      await t.pump();
      await t.tap(find.widgetWithText(OutlinedButton, '우리동네 공작소'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      await t.tap(find.text('동작구 걷기 동호회').last);
      await t.pumpAndSettle();
      expect(find.text('새 모임 칭호'), findsOneWidget);
      repo.first.complete([const GroupCardTitle('old', '이전 모임 칭호')]);
      await t.pumpAndSettle();
      expect(find.text('이전 모임 칭호'), findsNothing);
      expect(find.text('새 모임 칭호'), findsOneWidget);
      expect(
        t.widget<SiniearGroupCard>(find.byType(SiniearGroupCard)).badge,
        isNotNull,
      );
    },
  );
  testWidgets(
    'N01 opens group card and personal card link works; empty and failed data stay distinct',
    (t) async {
      screen(t);
      await t.pumpWidget(
        SiniearApp(groupCardRepository: LocalGroupCardRepository.preview()),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('내 프로필'));
      await t.pumpAndSettle();
      expect(find.byType(ProfilePage), findsOneWidget);
      await t.scrollUntilVisible(
        find.text('모임 소속 명함'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('모임 소속 명함'));
      await t.pumpAndSettle();
      expect(find.byType(GroupCardPage), findsOneWidget);
      await t.scrollUntilVisible(
        find.text('개인 명함 보기'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('개인 명함 보기'));
      await t.pumpAndSettle();
      expect(find.byType(PersonalCardPage), findsOneWidget);
      final failed = FailingGroups();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: GroupCardPage(repository: failed),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('소속 조회 실패'), findsOneWidget);
      expect(find.text('아직 모임 소속 명함이 없어요.'), findsNothing);
      failed.fail = false;
      await t.tap(find.text('다시 불러오기'));
      await t.pumpAndSettle();
      expect(find.text('아직 모임 소속 명함이 없어요.'), findsOneWidget);
    },
  );
  testWidgets(
    'Group selector and title list remain usable at 320px and 2x text',
    (t) async {
      screen(t, const Size(320, 640));
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: GroupCardPage(repository: LocalGroupCardRepository.preview()),
        ),
      );
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('받은 활동 칭호'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      expect(find.text('받은 활동 칭호'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  test(
    'API reads active memberships, matching group cards, titles and protected badge without writes',
    () async {
      final sample = LocalGroupCardRepository.preview().cards.last;
      final calls = <String>[];
      final api = ApiClient(
        const ApiConfig(
          origin: 'https://example.test',
          token: 'token',
          userId: 'user',
          seniorId: 'senior',
        ),
        client: MockClient((r) async {
          expect(r.method, 'GET');
          expect(r.headers['Authorization'], 'Bearer token');
          calls.add(r.url.path);
          Object data;
          if (r.url.path == '/api/me/memberships') {
            data = {
              'items': [
                {
                  'id': sample.membershipId,
                  'group_id': sample.groupId,
                  'card_id': sample.id,
                },
              ],
              'next_cursor': null,
            };
          } else if (r.url.path.endsWith('/titles')) {
            data = {
              'items': [
                {'id': 'earned', 'label': '받은 칭호'},
              ],
            };
          } else if (r.url.path.endsWith('/badge')) {
            return http.Response.bytes(
              [1, 2, 3],
              200,
              headers: {'content-type': 'image/png'},
            );
          } else {
            data = sample.values;
          }
          return http.Response(
            jsonEncode(data),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(api.close);
      final repo = ApiGroupCardRepository(api);
      final card = (await repo.load()).single;
      expect((await repo.titles(card)).single.label, '받은 칭호');
      expect(await repo.badge(card), [1, 2, 3]);
      expect(calls, contains('/api/groups/walking/badge'));
      final hidden = GroupCardData({
        ...sample.values,
        'visible_fields': ['age_band'],
      });
      expect(hidden.text('role'), isEmpty);
      expect(hidden.text('title'), isEmpty);
      expect(
        hidden.membershipLabel(DateTime(2026, 11, 27)),
        '가입 1년차 · 2026.11.01 가입',
      );
    },
  );

  for (final index in [0, 1]) {
    testWidgets(
      '${index == 0 ? 'N04' : 'N08'} resolves a saved title ID from earned titles even without a projected label',
      (t) async {
        screen(t);
        final sample = LocalGroupCardRepository.preview().cards[index];
        final card = GroupCardData({
          ...sample.values,
          'visible_fields': ['age_band'],
          'fields': {'age_band': '60대'},
          'selected_title_tier': null,
        }, badgeAsset: sample.badgeAsset);
        final repo = LocalGroupCardRepository(
          cards: [card],
          awardedTitles: {
            card.membershipId: [
              const GroupCardTitle(
                'unselected',
                '다른 칭호',
                tier: TitleTier.diamond,
              ),
              GroupCardTitle(
                card.selectedTitleId!,
                '프로참석러',
                tier: TitleTier.gold,
              ),
            ],
          },
        );
        await t.pumpWidget(
          MaterialApp(
            theme: SiniearTheme.light,
            home: GroupCardPage(repository: repo),
          ),
        );
        await t.pumpAndSettle();
        expect(
          t
              .widget<SiniearGroupCard>(find.byType(SiniearGroupCard))
              .activityTitle,
          '프로참석러',
        );
        expect(
          t
              .widget<SiniearGroupCard>(find.byType(SiniearGroupCard))
              .activityTier,
          'gold',
        );
        expect((await repo.load()).single.text('title'), isEmpty);
        expect((await repo.load()).single.version, card.version);
        expect(find.text('다른 칭호'), findsOneWidget);
        expect(find.text('다이아'), findsWidgets);
        expect(t.takeException(), isNull);
      },
    );
  }
  for (final alreadySelected in [false, true]) {
    testWidgets(
      'Selecting ${alreadySelected ? 'an already selected hidden' : 'a new'} title publishes it in the member slot',
      (t) async {
        screen(t);
        final sample = LocalGroupCardRepository.preview().cards.first;
        var current = {
          ...sample.values,
          'selected_title_id': alreadySelected ? 'earned' : null,
          'visible_fields': ['age_band'],
          'fields': {'age_band': '60대'},
        };
        var saves = 0;
        final api = ApiClient(
          const ApiConfig(
            origin: 'https://example.test',
            token: 'token',
            userId: 'u',
            seniorId: 's',
          ),
          client: MockClient((request) async {
            Object data;
            if (request.method == 'PATCH') {
              saves++;
              expect(request.url.path, '/api/cards/${sample.id}');
              expect(request.headers['If-Match'], '"1"');
              final body = jsonDecode(request.body) as Map;
              expectSync(body['visible_fields'], [
                'age_band',
                'role',
                'group_intro',
                'title',
              ]);
              expect(body.containsKey('template_key'), isFalse);
              expect(body.containsKey('role'), isFalse);
              if (!alreadySelected) expect(body['selected_title_id'], 'earned');
              current = {
                ...current,
                ...Map<String, dynamic>.from(body),
                'version': 2,
                'selected_title_tier': 'silver',
                'fields': {'age_band': '60대', 'title': '프로참석러'},
              };
              data = current;
            } else if (request.url.path == '/api/me/memberships') {
              data = {
                'items': [
                  {
                    'id': sample.membershipId,
                    'group_id': sample.groupId,
                    'card_id': sample.id,
                  },
                ],
                'next_cursor': null,
              };
            } else if (request.url.path.endsWith('/encouragements')) {
              data = {
                'items': [],
                'next_cursor': null,
                'tag_counts': [
                  for (final tag in encouragementTags.keys)
                    {'tag': tag, 'count': 0},
                ],
              };
            } else if (request.url.path.endsWith('/titles')) {
              data = {
                'items': [
                  {'id': 'earned', 'label': '프로참석러', 'tier': 'silver'},
                ],
              };
            } else {
              expect(request.url.path, '/api/cards/${sample.id}');
              data = current;
            }
            return http.Response(
              jsonEncode(data),
              200,
              headers: {'content-type': 'application/json'},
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
        expect(
          t
              .widget<SiniearGroupCard>(find.byType(SiniearGroupCard))
              .activityTitle,
          alreadySelected ? '프로참석러' : '회원',
        );
        expect(find.text('선택됨 · 비공개'), findsNothing);
        await t.tap(find.text('모임 명함 꾸미기'));
        await t.pumpAndSettle();
        await t.tap(find.widgetWithText(OutlinedButton, '프로참석러'));
        await t.pumpAndSettle();
        expect(
          t
              .widget<SiniearGroupCard>(find.byType(SiniearGroupCard))
              .activityTitle,
          '프로참석러',
        );
        expect(
          t
              .widget<SiniearGroupCard>(find.byType(SiniearGroupCard))
              .activityTier,
          'silver',
        );
        await t.tap(find.text('모임 명함 저장'));
        await t.pumpAndSettle();
        expect(saves, 1);
        expect(find.byType(GroupCardPage), findsOneWidget);
        expect(
          t
              .widget<SiniearGroupCard>(find.byType(SiniearGroupCard))
              .activityTitle,
          '프로참석러',
        );
        expect(
          t
              .widget<SiniearGroupCard>(find.byType(SiniearGroupCard))
              .activityTier,
          'silver',
        );
        expect(find.text('선택됨 · 비공개'), findsNothing);
        expect(t.takeException(), isNull);
      },
    );
  }
  for (final (index, code) in [(0, 'n10'), (1, 'n12')]) {
    testWidgets(
      '$code editor matches Figma and previews only the earned selected title',
      (t) async {
        screen(t, const Size(400, 1192));
        final repo = LocalGroupCardRepository.preview();
        final key = GlobalKey();
        await t.pumpWidget(
          MaterialApp(
            theme: SiniearTheme.light,
            debugShowCheckedModeBanner: false,
            home: RepaintBoundary(
              key: key,
              child: GroupCardEditPage(
                repository: repo,
                card: repo.cards[index],
                now: () => DateTime(2026, 11, 27),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        await t.runAsync(
          () => precacheImage(
            const AssetImage('assets/cards/card-avatar.png'),
            t.element(find.byType(GroupCardEditPage)),
          ),
        );
        await t.pumpAndSettle();
        expect(
          t.getTopLeft(find.byType(SiniearGroupCard)),
          const Offset(24, 248),
        );
        expect(t.getSize(find.byType(SiniearGroupCard)), const Size(352, 200));
        expect(
          t.widget<SiniearGroupCard>(find.byType(SiniearGroupCard)).badge !=
              null,
          index == 1,
        );
        expect(find.byType(SiniearActivityTitleOption), findsNWidgets(3));
        expect(t.takeException(), isNull);
        if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
          await t.runAsync(() async {
            final b =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final img = await b.toImage();
            final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
            await File(
              'build/${code}_preview.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            img.dispose();
          });
        }
        await t.tap(find.widgetWithText(OutlinedButton, '프로참석러'));
        await t.pumpAndSettle();
        expect(
          t
              .widget<SiniearGroupCard>(find.byType(SiniearGroupCard))
              .activityTitle,
          '프로참석러',
        );
        expect(
          (await repo.load())[index].selectedTitleId,
          repo.cards[index].selectedTitleId,
        );
      },
    );
  }
  testWidgets(
    'Group editor saves to the selected membership and refreshes both card sides',
    (t) async {
      screen(t);
      final repo = LocalGroupCardRepository.preview();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: GroupCardPage(repository: repo),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('모임 명함 꾸미기'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(OutlinedButton, '프로참석러'));
      await t.enterText(find.byType(TextFormField).first, '함께 만들어요');
      await t.tap(find.text('모임 명함 저장'));
      await t.pumpAndSettle();
      expect(find.byType(GroupCardEditPage), findsNothing);
      expect(
        t.widget<SiniearGroupCard>(find.byType(SiniearGroupCard)).activityTitle,
        '프로참석러',
      );
      expect(
        t.widget<SiniearGroupCardBack>(find.byType(SiniearGroupCardBack)).role,
        '함께 만들어요',
      );
      final rows = await repo.load();
      expect(rows.first.version, 2);
      expect(rows.last.version, 1);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('N11 matches Figma and supports large text without clipping', (
    t,
  ) async {
    screen(t, const Size(400, 1040));
    final key = GlobalKey();
    await t.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: key,
          child: ProfileAppearancePage(
            initial: const ProfileAppearance(),
            pickPhoto: () async => null,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.text('사진·캐릭터 선택')).dy, 80);
    expect(t.getSize(find.byType(SiniearProfileAvatar)), const Size(64, 64));
    expect(t.getTopLeft(find.text('이 모습 사용하기')).dy, greaterThan(940));
    if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
      await t.runAsync(() async {
        final b =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await b.toImage();
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        await File(
          'build/n11_preview.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        img.dispose();
      });
    }
    await t.tap(find.text('사진 선택'));
    await t.pumpAndSettle();
    expect(find.text('선택됨'), findsOneWidget);
    t.view.physicalSize = const Size(320, 700);
    await t.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        builder: (_, child) => MediaQuery(
          data: MediaQueryData(
            size: const Size(320, 700),
            textScaler: TextScaler.linear(2),
          ),
          child: child!,
        ),
        home: const ProfileAppearancePage(initial: ProfileAppearance()),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
  test(
    'Group PATCH uses version and preserves color, hidden fields and other memberships',
    () async {
      final sample = LocalGroupCardRepository.preview().cards.first;
      final card = GroupCardData({
        ...sample.values,
        'color_code': '#2062D1',
        'template_key': 'classic',
        'visible_fields': ['age_band'],
        'version': 7,
      });
      final api = ApiClient(
        const ApiConfig(
          origin: 'https://example.test',
          token: 'token',
          userId: 'u',
          seniorId: 's',
        ),
        client: MockClient((r) async {
          expect(r.method, 'PATCH');
          expect(r.url.path, '/api/cards/${card.id}');
          expect(r.headers['If-Match'], '"7"');
          expect(r.headers['Authorization'], 'Bearer token');
          expect(jsonDecode(r.body), {
            'role': '정리 도우미',
            'color_code': '#2062D1',
          });
          return http.Response(
            jsonEncode({...card.values, 'role': '정리 도우미', 'version': 8}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(api.close);
      final saved = await ApiGroupCardRepository(
        api,
      ).save(card, {'role': '정리 도우미'});
      expect(saved.version, 8);
      expect(saved.text('role'), isEmpty);
      expect(saved.values['template_key'], 'classic');
      expect(saved.selectedTitleId, card.selectedTitleId);
    },
  );
  testWidgets(
    'A stale group card preserves draft and blocks repeated saves until explicit reload',
    (t) async {
      screen(t);
      final repo = LocalGroupCardRepository.preview();
      final stale = repo.cards.first;
      await repo.save(stale, {'role': '서버의 새 내용'});
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: GroupCardEditPage(repository: repo, card: stale),
        ),
      );
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField).first, '입력 유지');
      await t.tap(find.text('모임 명함 저장'));
      await t.pumpAndSettle();
      expect(
        t
            .widget<TextFormField>(find.byType(TextFormField).first)
            .controller!
            .text,
        '입력 유지',
      );
      expect(
        t
            .widget<FilledButton>(find.widgetWithText(FilledButton, '모임 명함 저장'))
            .onPressed,
        isNull,
      );
      await t.scrollUntilVisible(
        find.text('최신 명함 확인'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(find.text('최신 명함 확인'));
      await t.pumpAndSettle();
      await t.tap(find.text('계속 편집'));
      await t.pumpAndSettle();
      expect(
        t
            .widget<TextFormField>(find.byType(TextFormField).first)
            .controller!
            .text,
        '입력 유지',
      );
      expect((await repo.load()).first.values['role'], '서버의 새 내용');
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Saving back content publishes role and introduction even with no earned titles',
    (t) async {
      screen(t);
      final original = LocalGroupCardRepository.preview().cards.first;
      final card = GroupCardData({
        ...original.values,
        'selected_title_id': null,
        'visible_fields': ['age_band'],
        'role': '비공개 역할',
      });
      final repo = LocalGroupCardRepository(cards: [card]);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: GroupCardPage(repository: repo),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('모임 명함 꾸미기'));
      await t.pumpAndSettle();
      expect(find.text('아직 받은 활동 칭호가 없어요.'), findsOneWidget);
      expect(
        t
            .widget<TextFormField>(find.byType(TextFormField).first)
            .controller!
            .text,
        '비공개 역할',
      );
      await t.enterText(find.byType(TextFormField).first, '새 비공개 역할');
      await t.enterText(find.byType(TextFormField).last, '함께하는 이웃입니다');
      await t.tap(find.text('모임 명함 저장'));
      await t.pumpAndSettle();
      expect((await repo.load()).single.values['role'], '새 비공개 역할');
      expect(
        t.widget<SiniearGroupCardBack>(find.byType(SiniearGroupCardBack)).role,
        '새 비공개 역할',
      );
      final saved = (await repo.load()).single;
      expect(
        saved.values['visible_fields'],
        containsAll(['age_band', 'role', 'group_intro']),
      );
      expect(saved.values['visible_fields'], isNot(contains('title')));
      expect(
        t
            .widget<SiniearGroupCardBack>(find.byType(SiniearGroupCardBack))
            .introduction,
        '함께하는 이웃입니다',
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Group editor scrolls with large text on a narrow phone', (
    t,
  ) async {
    screen(t, const Size(320, 700));
    final repo = LocalGroupCardRepository.preview();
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
        home: GroupCardEditPage(repository: repo, card: repo.cards.last),
      ),
    );
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byWidgetPredicate(
        (w) => w is SiniearProfileField && w.label == '소개 문장',
      ),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    expect(find.text('모임 명함 저장'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
