import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../api/api_client.dart';
import '../../api/api_config.dart';
import 'activity_region.dart';

enum AuthStatus { restoring, signedOut, profileRequired, ready, recovery }

abstract interface class SessionStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> clear();
}

class SecureSessionStore implements SessionStore {
  SecureSessionStore(String origin)
    : _key = 'siniear.session.${Uri.encodeComponent(origin)}';
  final String _key;
  final _storage = const FlutterSecureStorage();
  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);
  @override
  Future<void> clear() => _storage.delete(key: _key);
}

class LoginCanceled implements Exception {}

typedef KakaoSignIn = Future<String> Function();

class AuthController extends ChangeNotifier {
  AuthController({
    required ApiConfig config,
    required this.store,
    required this.kakaoSignIn,
    ApiClient? api,
  }) : _config = config {
    _api =
        api ??
        ApiClient(
          config,
          configProvider: () => _config,
          onUnauthorized: refresh,
          onAuthenticationRejected: clearSession,
        );
  }
  ApiConfig _config;
  ApiConfig get config => _config;
  final SessionStore store;
  final KakaoSignIn kakaoSignIn;
  late final ApiClient _api;
  AuthStatus status = AuthStatus.restoring;
  String? error;
  String? _refreshToken;
  String? _nickname;
  String get nickname => _nickname ?? '회원';
  bool _createdProfileThisSession = false;
  bool get createdProfileThisSession => _createdProfileThisSession;
  void updateProfileDetails({
    required String seniorId,
    required String nickname,
    required String regionCode,
  }) {
    if (seniorId != _config.seniorId) return;
    _nickname = nickname;
    _config = _config.copyWith(
      regionCode: regionCode,
      regionLabel:
          ActivityRegions.forCode(regionCode)?.label ??
          (regionCode == _config.regionCode
              ? _config.regionLabel
              : '지역 $regionCode'),
    );
    _changed();
  }

  Future<void>? _refreshing;
  bool busy = false;
  bool _disposed = false;
  int _generation = 0;
  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> restore() async {
    if (busy) return;
    busy = true;
    status = AuthStatus.restoring;
    error = null;
    _changed();
    try {
      final saved = await store.read();
      if (saved == null) {
        status = AuthStatus.signedOut;
      } else {
        final Map<String, dynamic> data;
        try {
          data = Map<String, dynamic>.from(jsonDecode(saved) as Map);
          _config = _config.copyWith(
            token: _string(data, 'access_token'),
            userId: _string(data, 'user_id'),
            seniorId: '',
          );
          _refreshToken = _string(data, 'refresh_token');
        } on Object {
          await clearSession();
          return;
        }
        await _loadAccount();
      }
    } on ApiException catch (e) {
      if (e.status == 401) {
        await clearSession();
        error = '로그인이 만료됐어요. 다시 로그인해 주세요.';
      } else {
        status = AuthStatus.recovery;
        error = e.message;
      }
    } on Object {
      status = AuthStatus.recovery;
      error = '로그인 정보를 불러오지 못했어요. 다시 시도해 주세요.';
    } finally {
      busy = false;
      _changed();
    }
  }

  Future<void> login() async {
    if (busy) return;
    busy = true;
    error = null;
    _changed();
    try {
      final kakaoToken = await kakaoSignIn();
      if (kDebugMode) {
        debugPrint('[KakaoLogin] SDK succeeded; requesting backend session');
      }
      final data = await _api.request(
        'POST',
        'auth/kakao',
        authenticated: false,
        body: {'access_token': kakaoToken},
      );
      if (kDebugMode) {
        debugPrint('[KakaoLogin] Backend token exchange succeeded');
      }
      _config = _config.copyWith(
        userId: _string(data, 'user_id'),
        seniorId: '',
      );
      await _saveTokens(data);
      await _loadAccount();
    } on LoginCanceled {
      status = AuthStatus.signedOut;
    } on ApiException catch (e) {
      status = _refreshToken == null
          ? AuthStatus.signedOut
          : AuthStatus.recovery;
      error = e.message;
    } on Object {
      status = _refreshToken == null
          ? AuthStatus.signedOut
          : AuthStatus.recovery;
      error = '로그인을 완료하지 못했어요. 다시 시도해 주세요.';
    } finally {
      busy = false;
      _changed();
    }
  }

  Future<void> _loadAccount() async {
    final me = await _api.request('GET', 'users/me');
    _config = _config.copyWith(
      userId: _string(me, 'user_id'),
      seniorId: me['senior_id'] as String? ?? '',
    );
    if (_config.seniorId.isEmpty) {
      status = AuthStatus.profileRequired;
      return;
    }
    final profile = await _api.request('GET', 'seniors/${_config.seniorId}');
    final regionCode = _string(profile, 'region_code');
    _nickname = profile['nickname'] is String
        ? profile['nickname'] as String
        : null;
    _config = _config.copyWith(
      regionCode: regionCode,
      regionLabel:
          ActivityRegions.forCode(regionCode)?.label ??
          (regionCode == _config.regionCode
              ? _config.regionLabel
              : '지역 $regionCode'),
    );
    status = AuthStatus.ready;
  }

  Future<void> createProfile(String nickname, String regionCode) async {
    if (busy) return;
    busy = true;
    error = null;
    _changed();
    try {
      await _api.request(
        'POST',
        'seniors',
        body: {'nickname': nickname.trim(), 'region_code': regionCode.trim()},
      );
      _createdProfileThisSession = true;
      await _loadAccount();
    } on ApiException catch (e) {
      // A prior response may have been lost after the profile was saved.
      if (e.status == 409) {
        try {
          await _loadAccount();
          _createdProfileThisSession = true;
        } on Object {
          error = e.message;
        }
      } else {
        error = e.message;
      }
    } on Object {
      error = '프로필을 저장하지 못했어요. 입력을 유지했으니 다시 확인해 주세요.';
    } finally {
      busy = false;
      _changed();
    }
  }

  Future<void> _saveTokens(dynamic data) async {
    final access = _string(data, 'access_token');
    final refresh = _string(data, 'refresh_token');
    // Persist the rotated pair together before allowing requests to resume.
    await store.write(
      jsonEncode({
        'access_token': access,
        'refresh_token': refresh,
        'user_id': _config.userId,
      }),
    );
    _config = _config.copyWith(token: access);
    _refreshToken = refresh;
  }

  Future<void> refresh() =>
      _refreshing ??= _renew().whenComplete(() => _refreshing = null);
  Future<void> _renew() async {
    final generation = _generation;
    final token = _refreshToken;
    if (token == null) throw const ApiException('다시 로그인해 주세요.', status: 401);
    try {
      final result = await _api.request(
        'POST',
        'auth/refresh',
        authenticated: false,
        body: {'refresh_token': token},
      );
      if (generation != _generation) {
        throw const ApiException('로그인이 종료됐어요.', status: 401);
      }
      await _saveTokens(result);
    } on ApiException catch (e) {
      if (e.status == 401 && generation == _generation) await clearSession();
      rethrow;
    }
  }

  Future<void> clearSession() async {
    _generation++;
    _config = _config.copyWith(token: '', userId: '', seniorId: '');
    _refreshToken = null;
    _nickname = null;
    _createdProfileThisSession = false;
    status = AuthStatus.signedOut;
    try {
      await store.clear();
    } finally {
      _changed();
    }
  }

  Future<void> logout() async {
    if (busy) return;
    busy = true;
    error = null;
    _changed();
    try {
      final refreshToken = _refreshToken;
      if (refreshToken != null && _config.token.isNotEmpty) {
        try {
          await _api.request(
            'POST',
            'auth/logout',
            body: {'refresh_token': refreshToken},
            retryAuthentication: false,
          );
        } on Object {
          // Offline or expired sessions must still be removable on this device.
          if (kDebugMode) {
            debugPrint(
              '[Logout] Server revocation not confirmed; clearing local session',
            );
          }
        }
      }
    } finally {
      try {
        await clearSession();
      } finally {
        busy = false;
        _changed();
      }
    }
  }

  static String _string(dynamic data, String key) {
    final value = data is Map ? data[key] : null;
    if (value is! String || value.isEmpty) {
      throw const ApiException('로그인 응답 형식을 확인해 주세요.');
    }
    return value;
  }

  @override
  void dispose() {
    _disposed = true;
    _api.close();
    super.dispose();
  }
}
