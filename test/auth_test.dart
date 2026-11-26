import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/api/api_config.dart';
import 'package:siniear_fe/features/auth/auth_controller.dart';
import 'package:siniear_fe/features/auth/auth_gate.dart';

class MemoryStore implements SessionStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String value) async {
    this.value = value;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

const base = ApiConfig(
  origin: 'https://example.test',
  userId: '',
  seniorId: '',
  token: '',
);
http.Response response(Object payload, [int status = 200]) => http.Response(
  jsonEncode(payload),
  status,
  headers: {'content-type': 'application/json'},
);
const pair = {
  'access_token': 'server-access',
  'refresh_token': 'server-refresh',
  'expires_in': 3600,
  'user_id': 'server-user',
};
const me = {
  'user_id': 'server-user',
  'senior_id': 'server-senior',
  'roles': ['senior'],
};
const profile = {
  'id': 'server-senior',
  'region_code': '11590',
  'nickname': '산책친구',
};

void main() {
  AuthController controller(
    MemoryStore store,
    Future<http.Response> Function(http.Request) handler, {
    KakaoSignIn? signIn,
  }) {
    late AuthController auth;
    final api = ApiClient(
      base,
      client: MockClient(handler),
      configProvider: () => auth.config,
      onUnauthorized: () => auth.refresh(),
      onAuthenticationRejected: () => auth.clearSession(),
    );
    auth = AuthController(
      config: base,
      store: store,
      kakaoSignIn: signIn ?? () async => 'kakao-only-token',
      api: api,
    );
    addTearDown(auth.dispose);
    return auth;
  }

  test(
    'Kakao token is exchanged once, server identity and profile are used',
    () async {
      final store = MemoryStore();
      final paths = <String>[];
      final auth = controller(store, (request) async {
        paths.add(request.url.path);
        if (request.url.path.endsWith('/auth/kakao')) {
          expect(request.headers.containsKey('Authorization'), isFalse);
          expect(jsonDecode(request.body), {
            'access_token': 'kakao-only-token',
          });
          return response(pair);
        }
        expect(request.headers['Authorization'], 'Bearer server-access');
        if (request.url.path.endsWith('/users/me')) return response(me);
        return response(profile);
      });
      await auth.restore();
      expect(auth.status, AuthStatus.signedOut);
      await auth.login();
      expect(auth.status, AuthStatus.ready);
      expect(auth.config.seniorId, 'server-senior');
      expect(auth.config.userId, 'server-user');
      expect(auth.config.regionCode, '11590');
      expect(auth.nickname, '산책친구');
      expect(auth.createdProfileThisSession, isFalse);
      expect(paths, [
        '/api/auth/kakao',
        '/api/users/me',
        '/api/seniors/server-senior',
      ]);
      expect(store.value, isNot(contains('kakao-only-token')));
      expect(jsonDecode(store.value!)['refresh_token'], 'server-refresh');
    },
  );
  test(
    'First login requires explicit profile registration before app entry',
    () async {
      var created = false;
      final auth = controller(MemoryStore(), (r) async {
        if (r.url.path.endsWith('/auth/kakao')) return response(pair);
        if (r.url.path.endsWith('/users/me')) {
          return response({
            ...me,
            'senior_id': created ? 'server-senior' : null,
          });
        }
        if (r.method == 'POST') {
          expect(r.url.path, '/api/seniors');
          expect(jsonDecode(r.body), {
            'nickname': '산책친구',
            'region_code': '11590',
          });
          created = true;
          return response(profile, 201);
        }
        return response(profile);
      });
      await auth.login();
      expect(auth.status, AuthStatus.profileRequired);
      expect(auth.config.seniorId, isEmpty);
      await auth.createProfile(' 산책친구 ', '11590');
      expect(auth.status, AuthStatus.ready);
      expect(auth.createdProfileThisSession, isTrue);
      await auth.clearSession();
      expect(auth.createdProfileThisSession, isFalse);
      expect(auth.nickname, '회원');
    },
  );
  test(
    'Concurrent 401s rotate the pair once and preserve mutation headers on retry',
    () async {
      final store = MemoryStore()..value = jsonEncode(pair);
      var renewals = 0;
      final attempts = <http.Request>[];
      final auth = controller(store, (r) async {
        if (r.url.path.endsWith('/auth/refresh')) {
          renewals++;
          expect(r.headers.containsKey('Authorization'), isFalse);
          expect(jsonDecode(r.body), {'refresh_token': 'server-refresh'});
          await Future<void>.delayed(const Duration(milliseconds: 10));
          return response({
            'access_token': 'new-access',
            'refresh_token': 'new-refresh',
            'expires_in': 3600,
          });
        }
        if (r.url.path.endsWith('/users/me')) return response(me);
        return response(profile);
      });
      await auth.restore();
      final client = ApiClient(
        auth.config,
        configProvider: () => auth.config,
        onUnauthorized: auth.refresh,
        client: MockClient((r) async {
          attempts.add(r);
          return r.headers['Authorization'] == 'Bearer server-access'
              ? response({}, 401)
              : response({'ok': true});
        }),
      );
      addTearDown(client.close);
      await Future.wait([
        for (var i = 0; i < 2; i++)
          client.request(
            'POST',
            'meetings/$i/registrations',
            headers: {'Idempotency-Key': 'key-$i'},
          ),
      ]);
      expect(renewals, 1);
      expect(auth.config.token, 'new-access');
      expect(jsonDecode(store.value!)['refresh_token'], 'new-refresh');
      expect(attempts, hasLength(4));
      for (final r in attempts) {
        expect(r.headers['Idempotency-Key'], 'key-${r.url.path.split('/')[3]}');
      }
    },
  );
  test(
    'Expired refresh token clears stored session and returns to login',
    () async {
      final store = MemoryStore()..value = jsonEncode(pair);
      final auth = controller(
        store,
        (r) async => response({
          'error': {'message': 'expired'},
        }, 401),
      );
      await auth.restore();
      expect(auth.status, AuthStatus.signedOut);
      expect(store.value, isNull);
      expect(auth.config.token, isEmpty);
    },
  );
  test('Network failure during restore keeps session for retry', () async {
    final store = MemoryStore()..value = jsonEncode(pair);
    final auth = controller(
      store,
      (r) async => throw http.ClientException('offline'),
    );
    await auth.restore();
    expect(auth.status, AuthStatus.recovery);
    expect(store.value, isNotNull);
  });
  test('Canceled Kakao login sends no server request', () async {
    var requests = 0;
    final auth = controller(MemoryStore(), (r) async {
      requests++;
      return response(pair);
    }, signIn: () async => throw LoginCanceled());
    await auth.login();
    expect(auth.status, AuthStatus.signedOut);
    expect(auth.error, isNull);
    expect(requests, 0);
  });
  testWidgets(
    'Login gate exposes debug preview while login configuration is missing',
    (tester) async {
      final auth = AuthController(
        config: base,
        store: MemoryStore(),
        kakaoSignIn: () async => 'unused',
      );
      await tester.pumpWidget(
        AuthGate(
          controller: auth,
          loginConfigured: false,
          signedInBuilder: (_) => const SizedBox(),
          previewBuilder: (_) => const MaterialApp(
            locale: Locale('ko', 'KR'),
            supportedLocales: [Locale('ko', 'KR')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Text('미리보기 화면'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton).first).onPressed,
        isNull,
      );
      await tester.longPress(find.text('신이어 · 우리 동네 이웃과 함께'));
      await tester.pumpAndSettle();
      expect(find.text('미리보기 화면'), findsOneWidget);
    },
  );
}
