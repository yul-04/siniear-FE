import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/api/api_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/app.dart';
import 'package:siniear_fe/features/profile/group_card_repository.dart';
import 'package:siniear_fe/features/profile/new_title_dialog.dart';
import 'package:siniear_fe/features/profile/title_award_controller.dart';

class Source extends TitleAwardSource {
  @override
  String account = 'account-a';
  List<TitleAward> awards = [];
  bool fail = false;
  int calls = 0;
  Completer<void>? gate;
  @override
  Future<List<TitleAward>> scan() async {
    calls++;
    if (gate != null) await gate!.future;
    if (fail) throw StateError('offline');
    return awards;
  }
}

class Store extends MemoryTitleAwardStore {
  bool fail = false;
  @override
  Future<void> write(Map<String, dynamic> value) async {
    if (fail) throw StateError('storage unavailable');
    await super.write(value);
  }
}

TitleAward award({String id = 'regular-walking', TitleTier? tier}) =>
    TitleAward(
      membershipId: 'membership-walking',
      groupId: 'walking',
      groupName: '동작구 걷기 동호회',
      titleId: id,
      label: '프로참석러',
      tier: tier,
    );

void main() {
  test(
    'API source reads authoritative memberships and titles without mutation',
    () async {
      final card = (await LocalGroupCardRepository.preview().load()).last;
      final paths = <String>[];
      final api = ApiClient(
        const ApiConfig(
          origin: 'https://example.test',
          userId: 'u',
          seniorId: 's',
          token: 'token',
        ),
        client: MockClient((request) async {
          expectSync(request.method, 'GET');
          expectSync(request.headers['Authorization'], 'Bearer token');
          paths.add(request.url.path);
          final Object body;
          if (request.url.path == '/api/me/memberships') {
            body = {
              'items': [
                {
                  'id': card.membershipId,
                  'group_id': card.groupId,
                  'card_id': card.id,
                },
              ],
              'next_cursor': null,
            };
          } else if (request.url.path == '/api/cards/${card.id}') {
            body = card.values;
          } else {
            expectSync(
              request.url.path,
              '/api/me/memberships/${card.membershipId}/titles',
            );
            body = {
              'items': [
                {'id': 'earned', 'label': '프로참석러', 'tier': 'gold'},
              ],
            };
          }
          return http.Response(
            jsonEncode(body),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      final awards = await ApiTitleAwardSource(
        api,
        ApiGroupCardRepository(api),
      ).scan();
      expect(paths.length, 3);
      expect(awards.single.membershipId, card.membershipId);
      expect(awards.single.displayLabel, '프로참석러 | 골드');
    },
  );
  testWidgets('Background polling pauses and resume detects an award once', (
    t,
  ) async {
    final source = Source();
    final controller = TitleAwardController(source, Store());
    await t.pumpWidget(
      SiniearApp(
        titleAwardController: controller,
        homeOverride: const Scaffold(),
      ),
    );
    await t.pumpAndSettle();
    final before = source.calls;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    source.awards = [award()];
    await t.pump(const Duration(seconds: 120));
    expect(source.calls, before);
    expect(find.byType(NewTitleDialog), findsNothing);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.byType(NewTitleDialog), findsOneWidget);
    await t.tap(find.text('나중에'));
    await t.pumpAndSettle();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.byType(NewTitleDialog), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pumpAndSettle();
    controller.dispose();
  });
  test(
    'Baseline is silent, actual new awards persist until dismissed and do not repeat',
    () async {
      final source = Source()..awards = [award(id: 'old')];
      final store = Store();
      var controller = TitleAwardController(source, store);
      expect(await controller.check(), isTrue);
      expect(controller.next, isNull);
      source.awards = [award(id: 'old'), award()];
      await controller.check();
      expect(controller.next?.titleId, 'regular-walking');
      controller.dispose();
      controller = TitleAwardController(source, store);
      expect(
        controller.next,
        isNull,
      ); // Pending awards must be revalidated first.
      await controller.check();
      await controller.acknowledge(controller.next!);
      controller.dispose();
      controller = TitleAwardController(source, store);
      await controller.check();
      expect(controller.next, isNull);
      controller.dispose();
    },
  );
  test('Tier upgrades notify, renames and downgrades do not', () async {
    final source = Source()..awards = [award(tier: TitleTier.silver)];
    final controller = TitleAwardController(source, Store());
    await controller.check();
    source.awards = [award(tier: TitleTier.gold)];
    await controller.check();
    expect(controller.next?.displayLabel, '프로참석러 | 골드');
    await controller.acknowledge(controller.next!);
    source.awards = [award(tier: TitleTier.silver)];
    await controller.check();
    source.awards = [award(tier: TitleTier.gold)];
    await controller.check();
    expect(controller.next, isNull);
    controller.dispose();
  });
  test(
    'Failures do not consume new awards; revoked pending awards are removed',
    () async {
      final source = Source();
      final store = Store();
      final controller = TitleAwardController(source, store);
      await controller.check();
      source.awards = [award()];
      source.fail = true;
      expect(await controller.check(), isFalse);
      source.fail = false;
      store.fail = true;
      expect(await controller.check(), isFalse);
      expect(controller.next, isNull);
      store.fail = false;
      await controller.check();
      expect(controller.next, isNotNull);
      source.awards = [];
      await controller.check();
      expect(controller.next, isNull);
      controller.dispose();
    },
  );
  test(
    'Failed acknowledgement stays silent in this session and retries cleanup',
    () async {
      final source = Source();
      final store = Store();
      final controller = TitleAwardController(source, store);
      await controller.check();
      source.awards = [award()];
      await controller.check();
      store.fail = true;
      expect(await controller.acknowledge(controller.next!), isFalse);
      expect(controller.next, isNull);
      store.fail = false;
      await controller.check();
      final restarted = TitleAwardController(source, store);
      await restarted.check();
      expect(restarted.next, isNull);
      controller.dispose();
      restarted.dispose();
    },
  );
  test('Checks coalesce and reject a changed account before writing', () async {
    final source = Source()..gate = Completer<void>();
    final store = Store();
    final controller = TitleAwardController(source, store);
    final first = controller.check();
    final second = controller.check();
    await Future<void>.delayed(Duration.zero);
    expect(source.calls, 1);
    source.account = 'account-b';
    source.gate!.complete();
    expect(await first, isFalse);
    expect(await second, isFalse);
    expect(store.data, isNull);
    controller.dispose();
  });

  testWidgets(
    'Real app shows new award and opens its title list without a second popup',
    (t) async {
      t.view.physicalSize = const Size(400, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final source = Source();
      final controller = TitleAwardController(source, Store());
      final cards = LocalGroupCardRepository.preview();
      await t.pumpWidget(
        SiniearApp(
          titleAwardController: controller,
          groupCardRepository: cards,
          homeOverride: const Scaffold(body: Text('home')),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(NewTitleDialog), findsNothing);
      source.awards = [award()];
      await controller.check();
      await t.pumpAndSettle();
      expect(find.byType(NewTitleDialog), findsOneWidget);
      await t.tap(find.text('받은 칭호 보기'));
      await t.pumpAndSettle();
      expect(find.byType(NewTitleDialog), findsNothing);
      expect(
        find.byKey(const ValueKey('group-card-titles')).hitTestable(),
        findsOneWidget,
      );
      expect((await cards.load()).last.selectedTitleId, 'founder-walking');
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      controller.dispose();
    },
  );
  testWidgets(
    'Awards wait during editing and later closes without selecting a title',
    (t) async {
      final source = Source();
      final controller = TitleAwardController(source, Store());
      late BuildContext home;
      await t.pumpWidget(
        SiniearApp(
          titleAwardController: controller,
          homeOverride: Builder(
            builder: (context) {
              home = context;
              return const Scaffold();
            },
          ),
          routeOverrides: {
            '/profile/edit': (_) => const Scaffold(body: TextField()),
          },
        ),
      );
      await t.pumpAndSettle();
      Navigator.of(home).pushNamed('/profile/edit');
      await t.pumpAndSettle();
      source.awards = [award()];
      await controller.check();
      await t.pumpAndSettle();
      expect(find.byType(NewTitleDialog), findsNothing);
      Navigator.of(home).pop();
      await t.pumpAndSettle();
      await t.pump(const Duration(milliseconds: 600));
      await t.pumpAndSettle();
      expect(find.byType(NewTitleDialog), findsOneWidget);
      await t.tap(find.text('나중에'));
      await t.pumpAndSettle();
      await controller.check();
      await t.pumpAndSettle();
      expect(find.byType(NewTitleDialog), findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      controller.dispose();
    },
  );
}
