import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/api/api_config.dart';
import 'package:siniear_fe/features/card_book/card_exchange_repository.dart';
import 'package:siniear_fe/features/profile/personal_card_repository.dart';
import 'package:siniear_fe/features/profile/profile_repository.dart';

const config = ApiConfig(
  origin: 'https://example.test',
  token: 'login-token',
  userId: 'user',
  seniorId: 'senior',
);
http.Response json(Object data, [int status = 200]) => http.Response(
  jsonEncode(data),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
final future = DateTime.now()
    .toUtc()
    .add(const Duration(hours: 1))
    .toIso8601String();
const token = 'opaque-exchange-token.example-signature';
const ownId = '80000000-0000-4000-8000-000000000004';
Map<String, dynamic> saved() => {
  'id': '90000000-0000-4000-8000-000000000005',
  'my_card_id': ownId,
  'peer_card': exchangePreviewCard().values,
  'exchanged_at': '2026-11-27T15:00:00+09:00',
  'exchange_method': 'qr',
};

void main() {
  test(
    'Issue, token preview, and accept follow documented bodies; uncertain retries reuse one key',
    () async {
      final accepts = <http.Request>[];
      final seen = <String>[];
      final api = ApiClient(
        config,
        client: MockClient((request) async {
          seen.add(request.url.path);
          expect(request.headers['Authorization'], 'Bearer login-token');
          final body = jsonDecode(request.body);
          switch (request.url.path) {
            case '/api/exchange-offers':
              expect(body, {'card_id': ownId});
              return json({
                'offer_id': 'offer',
                'token': token,
                'expires_at': future,
              }, 201);
            case '/api/exchange-offers/preview':
              expect(body, {'token': token});
              return json({
                'card': exchangePreviewCard().values,
                'expires_at': future,
              });
            case '/api/exchanges':
              expect(body, {
                'token': token,
                'card_id': ownId,
                'exchange_method': 'qr',
              });
              accepts.add(request);
              if (accepts.length == 1) {
                return json({
                  'error': {'message': '다시 시도해 주세요.'},
                }, 503);
              }
              return json(saved(), 201);
            default:
              fail('Unexpected endpoint: ${request.url.path}');
          }
        }),
      );
      addTearDown(api.close);
      final repo = ApiCardExchangeRepository(
        api,
        LocalPersonalCardRepository(LocalProfileRepository()),
      );
      expect((await repo.offer(ownId)).token, token);
      expect((await repo.preview(token)).id, exchangePreviewCardId);
      await expectLater(
        repo.save(token, myCardId: ownId),
        throwsA(
          isA<ApiException>().having((e) => e.uncertain, 'uncertain', true),
        ),
      );
      final result = await repo.save(token, myCardId: ownId);
      expect(result.item.card.id, exchangePreviewCardId);
      expect(accepts[0].headers['Idempotency-Key'], isNotEmpty);
      expect(
        accepts[1].headers['Idempotency-Key'],
        accepts[0].headers['Idempotency-Key'],
      );
      await repo.save(token, myCardId: ownId);
      expect(accepts.length, 2);
      expect(seen.where((path) => path.contains('/cards/')), isEmpty);
    },
  );

  test(
    'No selected sharing card uses saved personal card and concurrent saves share a request',
    () async {
      final personal = LocalPersonalCardRepository(LocalProfileRepository());
      final own = await personal.save(null, const PersonalCardSettings());
      var accepts = 0;
      final api = ApiClient(
        config,
        client: MockClient((request) async {
          if (request.url.path.endsWith('/preview')) {
            return json({
              'card': exchangePreviewCard().values,
              'expires_at': future,
            });
          }
          accepts++;
          expect(jsonDecode(request.body)['card_id'], own.id);
          return json({...saved(), 'my_card_id': own.id}, 200);
        }),
      );
      addTearDown(api.close);
      final repo = ApiCardExchangeRepository(api, personal);
      await repo.preview(token);
      await Future.wait([repo.save(token), repo.save(token)]);
      expect(accepts, 1);
    },
  );

  test('Expired offers and previews never produce a usable exchange', () async {
    final expired = DateTime.now()
        .toUtc()
        .subtract(const Duration(seconds: 1))
        .toIso8601String();
    final api = ApiClient(
      config,
      client: MockClient(
        (request) async => request.url.path.endsWith('/preview')
            ? json({
                'card': exchangePreviewCard().values,
                'expires_at': expired,
              })
            : json({
                'offer_id': 'offer',
                'token': token,
                'expires_at': expired,
              }),
      ),
    );
    addTearDown(api.close);
    final repo = ApiCardExchangeRepository(
      api,
      LocalPersonalCardRepository(LocalProfileRepository()),
    );
    await expectLater(repo.offer(ownId), throwsA(isA<ApiException>()));
    await expectLater(repo.preview(token), throwsA(isA<ApiException>()));
    await expectLater(repo.save(token), throwsA(isA<ApiException>()));
  });

  test('Bad peer result cannot be mistaken for a successful save', () async {
    final api = ApiClient(
      config,
      client: MockClient(
        (request) async => request.url.path.endsWith('/preview')
            ? json({'card': exchangePreviewCard().values, 'expires_at': future})
            : json({
                ...saved(),
                'peer_card': {
                  ...exchangePreviewCard().values,
                  'id': 'wrong-peer',
                },
              }),
      ),
    );
    addTearDown(api.close);
    final repo = ApiCardExchangeRepository(
      api,
      LocalPersonalCardRepository(LocalProfileRepository()),
    );
    await repo.preview(token);
    await expectLater(
      repo.save(token, myCardId: ownId),
      throwsA(
        isA<ApiException>().having((e) => e.uncertain, 'uncertain', true),
      ),
    );
  });
}
