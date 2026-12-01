import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/api/api_config.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/features/profile/personal_card_repository.dart';

Map<String, dynamic> card({
  int version = 7,
  String template = 'default',
  String color = '#2062D1',
}) => {
  'id': 'card-1',
  'kind': 'personal',
  'name': '이웃친구',
  'version': version,
  'template_key': template,
  'color_code': color,
  'visible_fields': ['intro'],
  'fields': {'intro': '함께 산책해요'},
};
http.Response response(Object value, [int status = 200]) => http.Response(
  jsonEncode(value),
  status,
  headers: {'content-type': 'application/json'},
);
const config = ApiConfig(
  userId: 'user',
  origin: 'https://example.test',
  token: 'token',
  seniorId: 'senior',
);
void main() {
  test(
    'Visibility PATCH explicitly keeps color, quoted version, and unlisted fields',
    () async {
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          expect(r.method, 'PATCH');
          expect(r.headers['If-Match'], '"7"');
          expect(jsonDecode(r.body), {
            'template_key': 'default',
            'color_code': '#2062D1',
            'visible_fields': ['strengths', 'age_band'],
          });
          return response({
            ...card(version: 8),
            'visible_fields': ['strengths', 'age_band'],
            'fields': {
              'strengths': ['꼼꼼함'],
              'age_band': '60대',
            },
          });
        }),
      );
      addTearDown(api.close);
      final original = PersonalCard.fromJson({
        ...card(),
        'visible_fields': ['intro', 'strengths'],
      });
      final saved = await ApiPersonalCardRepository(api).save(
        original,
        original.settings.copy(visibleFields: ['strengths', 'age_band']),
      );
      expect(saved.version, 8);
      expect(PersonalCardContent.saved(saved).text('intro'), isEmpty);
    },
  );
  test(
    'Paged own-card lookup skips group cards, PATCH quotes version and preserves visibility',
    () async {
      final requests = <http.Request>[];
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          requests.add(r);
          expect(r.headers['Authorization'], 'Bearer token');
          if (r.url.path == '/api/me/cards') {
            return response(
              r.url.queryParameters['cursor'] == null
                  ? {
                      'items': [
                        {'kind': 'group', 'id': 'group-card'},
                      ],
                      'next_cursor': 'next',
                    }
                  : {
                      'items': [card()],
                      'next_cursor': null,
                    },
            );
          }
          if (r.method == 'GET') return response(card());
          expect(r.method, 'PATCH');
          expect(r.headers['If-Match'], '"7"');
          expect(jsonDecode(r.body), {
            'template_key': 'fresh_start',
            'color_code': '#F02820',
          });
          return response(
            card(version: 8, template: 'fresh_start', color: '#F02820'),
          );
        }),
      );
      addTearDown(api.close);
      final repo = ApiPersonalCardRepository(api);
      final original = (await repo.load())!;
      final saved = await repo.save(
        original,
        original.settings.copy(
          style: SiniearPersonalCardStyle.gradient,
          color: SiniearCardColor.red,
        ),
      );
      expect(saved.version, 8);
      expect(saved.settings.visibleFields, ['intro']);
      expect(saved.settings.color, SiniearCardColor.red);
      final count = requests.length;
      await repo.save(saved, saved.settings);
      expect(requests, hasLength(count));
    },
  );
  test(
    'First save creates once and 409 is surfaced without replay or silent overwrite',
    () async {
      var calls = 0;
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          calls++;
          expect(r.url.path, '/api/me/cards');
          expect(r.method, 'POST');
          expect(r.headers.containsKey('If-Match'), isFalse);
          expect(jsonDecode(r.body), {
            'template_key': 'classic',
            'color_code': '#1D961B',
            'visible_fields': ['intro'],
          });
          return response({
            'error': {'code': 'CARD_EXISTS', 'message': '이미 생성됨'},
          }, 409);
        }),
      );
      addTearDown(api.close);
      final repo = ApiPersonalCardRepository(api);
      await expectLater(
        repo.save(
          null,
          const PersonalCardSettings(
            style: SiniearPersonalCardStyle.pattern,
            visibleFields: ['intro'],
          ),
        ),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 409)),
      );
      expect(calls, 1);
    },
  );
  test('Saved card only renders server fields explicitly marked visible', () {
    final model = PersonalCard.fromJson({
      ...card(),
      'fields': {'intro': '공개 소개', 'job_title': '비공개 직무', 'age_band': '60대'},
    });
    final content = PersonalCardContent.saved(model);
    expect(content.text('intro'), '공개 소개');
    expect(content.text('job_title'), isEmpty);
    expect(content.text('age_band'), isEmpty);
  });
}
