import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/api/api_config.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/features/home/member_home_page.dart';
import 'package:siniear_fe/features/meetings/meeting_repository.dart';
import 'package:siniear_fe/features/profile/personal_card_page.dart';
import 'package:siniear_fe/features/profile/personal_card_repository.dart';
import 'package:siniear_fe/features/profile/profile_repository.dart';

const config = ApiConfig(
  origin: 'https://example.test',
  token: 'token',
  userId: 'user',
  seniorId: 'senior',
);
ProfileData profile({String? photoId = 'owned-photo'}) => ProfileData({
  ...ProfileData.sample.values,
  'id': 'senior',
  'photo_id': photoId,
});
Map<String, dynamic> cardData({bool hidden = false}) => {
  'id': 'own-card',
  'kind': 'personal',
  'version': 1,
  'name': '내 명함',
  'template_key': 'default',
  'color_code': '#1D961B',
  'visible_fields': hidden ? ['intro'] : ['intro', 'photo_url', 'avatar_key'],
  'fields': {
    'intro': '내 소개',
    'photo_url': 'https://untrusted.test/image.png',
    'avatar_key': 'default',
  },
};
http.Response json(Object data) => http.Response(
  jsonEncode(data),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  final bytes = File('assets/cards/card-avatar.png').readAsBytesSync();
  test(
    'Owner card reads the current profile photo, not the exchange-photo endpoint or arbitrary URL',
    () async {
      final paths = <String>[];
      final api = ApiClient(
        config,
        client: MockClient((request) async {
          paths.add(request.url.path);
          expect(request.url.host, 'example.test');
          expect(request.method, 'GET');
          expect(request.headers['Authorization'], 'Bearer token');
          expect(request.url.path, '/api/me/profile-photos/owned-photo');
          return http.Response.bytes(
            bytes,
            200,
            headers: {'content-type': 'image/png'},
          );
        }),
      );
      addTearDown(api.close);
      final result = await ApiPersonalCardRepository(
        api,
      ).photo(PersonalCard.fromJson(cardData()), profile: profile());
      expect(result, bytes);
      expect(paths, ['/api/me/profile-photos/owned-photo']);
    },
  );

  test(
    'Callers without a loaded profile resolve the owner profile before reading its photo',
    () async {
      final paths = <String>[];
      final api = ApiClient(
        config,
        client: MockClient((request) async {
          paths.add(request.url.path);
          if (request.url.path == '/api/seniors/senior') {
            return json(profile(photoId: 'latest-photo').values);
          }
          expect(request.url.path, '/api/me/profile-photos/latest-photo');
          return http.Response.bytes(bytes, 200);
        }),
      );
      addTearDown(api.close);
      expect(
        await ApiPersonalCardRepository(
          api,
        ).photo(PersonalCard.fromJson(cardData())),
        bytes,
      );
      expect(paths, [
        '/api/seniors/senior',
        '/api/me/profile-photos/latest-photo',
      ]);
    },
  );

  test(
    'Hidden or removed photos are never fetched even when the card has an old photo URL',
    () async {
      var reads = 0;
      final api = ApiClient(
        config,
        client: MockClient((request) async {
          reads++;
          return http.Response.bytes(bytes, 200);
        }),
      );
      addTearDown(api.close);
      final repo = ApiPersonalCardRepository(api);
      expect(
        await repo.photo(
          PersonalCard.fromJson(cardData(hidden: true)),
          profile: profile(),
        ),
        isNull,
      );
      expect(
        await repo.photo(
          PersonalCard.fromJson(cardData()),
          profile: profile(photoId: null),
        ),
        isNull,
      );
      expect(reads, 0);
    },
  );

  test(
    'A different account profile or an account switch cannot supply a photo for this card',
    () async {
      var current = config;
      var reads = 0;
      final api = ApiClient(
        config,
        configProvider: () => current,
        client: MockClient((request) async {
          reads++;
          current = config.copyWith(userId: 'other');
          return http.Response.bytes(bytes, 200);
        }),
      );
      addTearDown(api.close);
      final repo = ApiPersonalCardRepository(api);
      final card = PersonalCard.fromJson(cardData());
      await expectLater(
        repo.photo(
          card,
          profile: ProfileData({...profile().values, 'id': 'other-senior'}),
        ),
        throwsA(isA<ApiException>()),
      );
      expect(reads, 0);
      await expectLater(
        repo.photo(card, profile: profile()),
        throwsA(isA<ApiException>()),
      );
      expect(reads, 1);
    },
  );

  for (final home in [false, true]) {
    testWidgets(
      '${home ? 'Home' : 'Personal card'} displays the owner photo while the exchange endpoint is forbidden',
      (t) async {
        t.view.physicalSize = const Size(400, 1240);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final paths = <String>[];
        final api = ApiClient(
          config,
          client: MockClient((request) async {
            paths.add(request.url.path);
            if (request.url.path == '/api/seniors/senior') {
              return json(profile().values);
            }
            if (request.url.path == '/api/me/cards') {
              return json({
                'items': [
                  {'id': 'own-card', 'kind': 'personal'},
                ],
                'next_cursor': null,
              });
            }
            if (request.url.path == '/api/cards/own-card') {
              return json(cardData());
            }
            if (request.url.path == '/api/me/profile-photos/owned-photo') {
              return http.Response.bytes(
                bytes,
                200,
                headers: {'content-type': 'image/png'},
              );
            }
            return http.Response(
              jsonEncode({
                'error': {
                  'code': 'CARD_NOT_EXCHANGED',
                  'message': '교환 상대만 열람 가능',
                },
              }),
              403,
            );
          }),
        );
        addTearDown(api.close);
        final profiles = ApiProfileRepository(api),
            cards = ApiPersonalCardRepository(api);
        await t.pumpWidget(
          MaterialApp(
            theme: SiniearTheme.light,
            home: home
                ? MemberHomePage(
                    profiles: profiles,
                    cards: cards,
                    meetings: InMemoryMeetingRepository(),
                  )
                : PersonalCardPage(profiles: profiles, cards: cards),
          ),
        );
        await t.pumpAndSettle();
        final photo = t
            .widget<SiniearPersonalCardFront>(
              find.byType(SiniearPersonalCardFront),
            )
            .avatarImage;
        expect(photo, isA<MemoryImage>());
        expect((photo! as MemoryImage).bytes, bytes);
        expect(
          paths.where((path) => path == '/api/seniors/senior'),
          hasLength(1),
        );
        expect(paths, contains('/api/me/profile-photos/owned-photo'));
        expect(paths, isNot(contains('/api/cards/own-card/photo')));
        expect(find.text('사진을 불러오지 못했어요. 다시 불러오기'), findsNothing);
        expect(t.takeException(), isNull);
      },
    );
  }
}
