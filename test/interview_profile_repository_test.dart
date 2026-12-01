import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/api/api_config.dart';
import 'package:siniear_fe/features/profile/interview_profile_repository.dart';
import 'package:siniear_fe/features/profile/interview_repository.dart';
import 'package:siniear_fe/features/profile/personal_card_repository.dart';
import 'package:siniear_fe/features/profile/profile_repository.dart';

void main() {
  for (final (hasCard, rename) in [
    (false, false),
    (true, false),
    (true, true),
  ]) {
    test(
      'N02 saves ${rename ? 'a name edit' : 'a stale draft'} through profile PATCH and updates ${hasCard ? 'the existing' : 'a new'} card',
      () async {
        var profile = {
          ...ProfileData.sample.values,
          'id': 's',
          'version': 3,
          'intro': '현재 소개',
        };
        final settings = const PersonalCardSettings(
          visibleFields: ['intro', 'interests'],
        );
        var cardExists = hasCard;
        var creations = 0, patches = 0;
        final store = MemoryInterviewStore();
        final api = ApiClient(
          const ApiConfig(
            origin: 'https://example.test',
            userId: 'u',
            seniorId: 's',
            token: 'test',
          ),
          client: MockClient((request) async {
            http.Response json(Object value, [int status = 200]) =>
                http.Response(
                  jsonEncode(value),
                  status,
                  headers: {'content-type': 'application/json'},
                );
            Map<String, dynamic> card() => {
              'kind': 'personal',
              'id': 'card',
              'version': 2,
              'name': '홍길동',
              ...settings.toJson(),
              'fields': {
                for (final key in settings.visibleFields)
                  if (profile[key] != null) key: profile[key],
              },
            };
            if (request.url.path == '/api/interviews') {
              return json({
                'id': 'old',
                'version': 5,
                'profile_version': rename ? 3 : 1,
                'status': 'ready',
                'draft': {
                  'intro': '대화에서 정리한 소개',
                  'interests': ['사진'],
                },
              });
            }
            if (request.url.path == '/api/me/cards') {
              if (request.method == 'POST') {
                creations++;
                cardExists = true;
                return json(card(), 201);
              }
              return json({
                'items': cardExists
                    ? [
                        {'kind': 'personal', 'id': 'card'},
                      ]
                    : [],
                'next_cursor': null,
              });
            }
            if (request.url.path == '/api/cards/card') return json(card());
            if (request.url.path == '/api/seniors/s') {
              if (request.method == 'PATCH') {
                patches++;
                expect(request.headers['If-Match'], '"3"');
                final body = jsonDecode(request.body) as Map;
                expect(body['intro'], 'N02에서 확인한 소개');
                expect(body['interests'], ['사진']);
                profile = {
                  ...profile,
                  ...Map<String, dynamic>.from(body),
                  'version': 4,
                };
              }
              return json(profile);
            }
            // The server rejects this old interview even if a newer profile
            // version is supplied. It must not be used to save the reviewed form.
            fail(
              'Obsolete interview was used: ${request.method} ${request.url.path}',
            );
          }),
        );
        addTearDown(api.close);
        final controller = InterviewController(
          ApiInterviewRepository(api),
          store,
        );
        addTearDown(controller.dispose);
        await controller.open();
        final cards = ApiPersonalCardRepository(api);
        final editor = InterviewProfileRepository(
          controller: controller,
          profiles: ApiProfileRepository(api),
          cards: cards,
        );
        final loaded = await editor.load();
        expect(loaded.version, 3);
        expect(controller.view!.profileVersion, rename ? 3 : 1);
        final saved = await editor.save(
          loaded,
          ProfileDraft({'intro': 'N02에서 확인한 소개', if (rename) 'name': '새이름'}),
        );
        expect(saved.version, 4);
        if (rename) expect(saved.name, '새이름');
        expect(patches, 1);
        expect(creations, hasCard ? 0 : 1);
        final savedCard = (await cards.load())!;
        expect(
          PersonalCardContent.saved(savedCard).text('intro'),
          'N02에서 확인한 소개',
        );
        expect(PersonalCardContent.saved(savedCard).text('interests'), '사진');
        expect(savedCard.settings.visibleFields, settings.visibleFields);
        expect(await store.read(), isNull);
        expect(controller.view, isNull);
        expect(controller.savedProfile!.version, 4);
      },
    );
  }
  test(
    'N02 submits generated fields atomically and replays an uncertain save without replacing edits or card settings',
    () async {
      var profile = {
        ...ProfileData.sample.values,
        'id': 's',
        'version': 7,
        'intro': '이전 소개',
        'job_title': '이전 직무',
      };
      final settings = const PersonalCardSettings(
        visibleFields: ['intro', 'job_title', 'activity_goals'],
      );
      var cardVersion = 9;
      Map<String, dynamic> card() => {
        'id': 'card',
        'kind': 'personal',
        'version': cardVersion,
        'name': '홍길동',
        ...settings.toJson(),
        'fields': {
          for (final key in settings.visibleFields)
            if (profile[key] != null) key: profile[key],
        },
      };
      final confirmations = <http.Request>[];
      final previews = <http.Request>[];
      final api = ApiClient(
        const ApiConfig(
          origin: 'https://example.test',
          token: 'test',
          userId: 'u',
          seniorId: 's',
        ),
        client: MockClient((request) async {
          http.Response json(Object value) => http.Response(
            jsonEncode(value),
            200,
            headers: {'content-type': 'application/json'},
          );
          expect(request.method, isNot('PATCH'));
          switch (request.url.path) {
            case '/api/interviews':
              return json({
                'id': 'interview',
                'version': 3,
                'profile_version': 7,
                'status': 'ready',
                'draft': {
                  'intro': '나무로 이웃을 잇는 사람',
                  'activity_goals': ['작은 가구 만들기'],
                },
              });
            case '/api/seniors/s':
              return json(profile);
            case '/api/me/cards':
              return json({
                'items': [
                  {'id': 'card', 'kind': 'personal'},
                ],
                'next_cursor': null,
              });
            case '/api/cards/card':
              return json(card());
            case '/api/interviews/interview/preview':
              previews.add(request);
              return json(card());
            case '/api/interviews/interview/confirm':
              confirmations.add(request);
              if (confirmations.length == 1) {
                final body = jsonDecode(request.body) as Map;
                profile = {
                  ...profile,
                  ...Map<String, dynamic>.from(body['profile'] as Map),
                  'version': 8,
                };
                cardVersion++;
                throw http.ClientException('response lost after atomic save');
              }
              return json({'profile': profile, 'card': card()});
          }
          fail('Unexpected request: ${request.method} ${request.url.path}');
        }),
      );
      addTearDown(api.close);
      final controller = InterviewController(
        ApiInterviewRepository(api),
        MemoryInterviewStore(),
      );
      addTearDown(controller.dispose);
      await controller.open();
      final cards = ApiPersonalCardRepository(api);
      final editor = InterviewProfileRepository(
        controller: controller,
        profiles: ApiProfileRepository(api),
        cards: cards,
      );
      final loaded = await editor.load();
      expect(loaded.text('job_title'), '이전 직무');
      expect(loaded.text('intro'), '나무로 이웃을 잇는 사람');
      await expectLater(
        editor.save(
          loaded,
          const ProfileDraft({'intro': 'N02에서 수정한 소개', 'job_title': '목수'}),
        ),
        throwsA(isA<ApiException>()),
      );
      expect(editor.hasPendingSave, isTrue);
      final restored = await editor.load();
      expect(restored.text('intro'), 'N02에서 수정한 소개');
      final saved = await editor.save(
        restored,
        const ProfileDraft({'intro': '재시도에서 바꾸면 안 되는 내용'}),
      );
      expect(saved.text('intro'), 'N02에서 수정한 소개');
      expect(saved.text('job_title'), '목수');
      expect(editor.hasPendingSave, isFalse);
      expect(previews, hasLength(1));
      expect(confirmations, hasLength(2));
      expect(confirmations.first.body, previews.single.body);
      expect(confirmations.last.body, confirmations.first.body);
      expect(
        confirmations.last.headers['Idempotency-Key'],
        confirmations.first.headers['Idempotency-Key'],
      );
      final body = jsonDecode(confirmations.first.body) as Map;
      expect(body['version'], 3);
      expect(body['profile_version'], 7);
      expect(body['card_version'], 9);
      expect(body['visible_fields'], settings.visibleFields);
      final savedCard = (await cards.load())!;
      expect(
        PersonalCardContent.saved(savedCard).text('intro'),
        'N02에서 수정한 소개',
      );
      expect(PersonalCardContent.saved(savedCard).text('job_title'), '목수');
      expect(savedCard.fields.containsKey('experience'), isFalse);
    },
  );

  test(
    'N02 photo changes are included in the same profile and card confirmation',
    () async {
      final profiles = LocalProfileRepository();
      final cards = LocalPersonalCardRepository(profiles);
      final controller = InterviewController(
        LocalInterviewRepository(profiles, cards, completedPreview: true),
        MemoryInterviewStore(),
      );
      addTearDown(controller.dispose);
      await controller.open();
      final editor = InterviewProfileRepository(
        controller: controller,
        profiles: profiles,
        cards: cards,
      );
      final original = await editor.load();
      final photo = ProfilePhoto(Uint8List.fromList([1, 2, 3]), 'image/png');
      final saved = await editor.save(
        original,
        ProfileDraft({'avatar_key': 'default'}, photo: photo),
      );
      expect(saved.text('photo_id'), 'local-photo');
      final card = (await cards.load())!;
      expect(PersonalCardContent.saved(card).text('photo_url'), isNotEmpty);
      expect(await cards.photo(card), photo.bytes);
    },
  );
}
