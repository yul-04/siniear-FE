import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/api/api_config.dart';
import 'package:siniear_fe/features/profile/profile_repository.dart';

const config = ApiConfig(
  origin: 'https://example.test',
  userId: 'user',
  seniorId: 'profile',
  token: 'old',
);
ProfileData initial() => ProfileData({
  ...ProfileData.sample.values,
  'id': 'profile',
  'version': 7,
  'strengths': ['꼼꼼함'],
  'intro': '기존 소개',
});
http.Response response(Object data, [int status = 200]) => http.Response(
  jsonEncode(data),
  status,
  headers: {'content-type': 'application/json'},
);
void main() {
  test(
    'Profile PATCH saves the changed name without overwriting nickname',
    () async {
      final api = ApiClient(
        config,
        client: MockClient((request) async {
          expectSync(request.method, 'PATCH');
          expectSync(request.url.path, '/api/seniors/profile');
          expectSync(request.headers['If-Match'], '"7"');
          expectSync(jsonDecode(request.body), {'name': '김이웃'});
          return response({...initial().values, 'name': '김이웃', 'version': 8});
        }),
      );
      addTearDown(api.close);
      final saved = await ApiProfileRepository(
        api,
      ).save(initial(), const ProfileDraft({'name': '김이웃'}));
      expect(saved.name, '김이웃');
      expect(saved.nickname, initial().nickname);
      expect(saved.version, 8);
    },
  );
  test(
    'A rejected photo upload explains the size limit and never patches the profile',
    () async {
      final requests = <http.Request>[];
      final api = ApiClient(
        config,
        client: MockClient((request) async {
          requests.add(request);
          return http.Response(
            '<html>Request Entity Too Large</html>',
            413,
            headers: {'content-type': 'text/html'},
          );
        }),
      );
      addTearDown(api.close);
      await expectLater(
        ApiProfileRepository(api).save(
          initial(),
          ProfileDraft(
            {},
            photo: ProfilePhoto(Uint8List.fromList([1, 2, 3]), 'image/png'),
          ),
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.status, 'status', 413)
              .having((e) => e.message, 'message', contains('사진 용량')),
        ),
      );
      expect(requests, hasLength(1));
      expect(requests.single.url.path, '/api/me/profile-photos');
      expect(requests.single.method, 'POST');
    },
  );
  test(
    'Profile patch sends only changed fields with quoted version and omits unchanged name',
    () async {
      final requests = <http.Request>[];
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          requests.add(r);
          if (r.method == 'GET') return response(initial().values);
          expect(r.headers['If-Match'], '"7"');
          expect(jsonDecode(r.body), {
            'intro': null,
            'interests': ['산책', '사진'],
          });
          return response({
            ...initial().values,
            'version': 8,
            'intro': null,
            'interests': ['산책', '사진'],
          });
        }),
      );
      addTearDown(api.close);
      final repo = ApiProfileRepository(api);
      final data = await repo.load();
      final saved = await repo.save(
        data,
        const ProfileDraft({
          'intro': null,
          'interests': ['산책', '사진'],
          'nickname': '홍길동',
        }),
      );
      expect(saved.version, 8);
      expect(saved.list('strengths'), ['꼼꼼함']);
      expect(requests.last.url.path, '/api/seniors/profile');
      final count = requests.length;
      await repo.save(
        saved,
        ProfileDraft({
          'intro': null,
          'interests': ['산책', '사진'],
        }),
      );
      expect(requests.length, count);
    },
  );
  test(
    'Version conflict is surfaced without silent version overwrite or PATCH replay',
    () async {
      var calls = 0;
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          calls++;
          return response({
            'error': {'message': 'version conflict'},
          }, 409);
        }),
      );
      addTearDown(api.close);
      await expectLater(
        ApiProfileRepository(
          api,
        ).save(initial(), const ProfileDraft({'intro': '수정'})),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 409)),
      );
      expect(calls, 1);
    },
  );
  test(
    'Multipart upload rebuilds after 401 and retry after PATCH failure reuses the uploaded photo',
    () async {
      var token = 'old', uploads = 0, patches = 0, refreshes = 0;
      final photo = ProfilePhoto(
        Uint8List.fromList([255, 216, 255, 0, 1]),
        'image/jpeg',
      );
      final api = ApiClient(
        config,
        configProvider: () => config.copyWith(token: token),
        onUnauthorized: () async {
          refreshes++;
          token = 'new';
        },
        client: MockClient((r) async {
          if (r.url.path.endsWith('/profile-photos')) {
            uploads++;
            expect(
              r.headers['content-type'],
              startsWith('multipart/form-data; boundary='),
            );
            final body = latin1.decode(r.bodyBytes);
            expect(body, contains('name="file"'));
            expect(body, contains('filename="profile.jpg"'));
            expect(body, contains('image/jpeg'));
            if (r.headers['Authorization'] == 'Bearer old') {
              return response({}, 401);
            }
            return response({'photo_id': 'photo-id'}, 201);
          }
          patches++;
          expect(jsonDecode(r.body), {'photo_id': 'photo-id'});
          expect(r.headers['If-Match'], '"7"');
          if (patches == 1) {
            return response({
              'error': {'message': 'temporary'},
            }, 503);
          }
          return response({
            ...initial().values,
            'version': 8,
            'photo_id': 'photo-id',
          });
        }),
      );
      addTearDown(api.close);
      final repo = ApiProfileRepository(api);
      final draft = ProfileDraft({}, photo: photo);
      await expectLater(
        repo.save(initial(), draft),
        throwsA(isA<ApiException>()),
      );
      final saved = await repo.save(initial(), draft);
      expect(saved.values['photo_id'], 'photo-id');
      expect(uploads, 2);
      expect(patches, 2);
      expect(refreshes, 1);
    },
  );
  test(
    'Profile photo download preserves binary data behind bearer authentication',
    () async {
      final bytes = [255, 216, 255, 0, 32, 255, 217];
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          expect(r.headers['Authorization'], 'Bearer old');
          expect(r.url.path, '/api/me/profile-photos/photo-id');
          return http.Response.bytes(
            bytes,
            200,
            headers: {'content-type': 'image/jpeg'},
          );
        }),
      );
      addTearDown(api.close);
      expect(await ApiProfileRepository(api).photo('photo-id'), bytes);
    },
  );
}
