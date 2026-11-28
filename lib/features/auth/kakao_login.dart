import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';
import '../../api/api_client.dart';
import 'auth_controller.dart';

bool get supportsKakaoLogin =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

Future<String> signInWithKakao() async {
  if (!supportsKakaoLogin) {
    throw const ApiException('카카오 로그인은 Android 또는 iPhone에서 진행해 주세요.');
  }
  try {
    // Emulators without KakaoTalk use the Kakao account browser flow.
    if (await isKakaoTalkInstalled()) {
      try {
        return (await UserApi.instance.loginWithKakaoTalk()).accessToken;
      } on PlatformException catch (e) {
        if (e.code == 'CANCELED') throw LoginCanceled();
      } on KakaoException catch (e) {
        if (e is KakaoClientException &&
            e.reason == ClientErrorCause.cancelled) {
          throw LoginCanceled();
        }
      }
    }
    return (await UserApi.instance.loginWithKakaoAccount()).accessToken;
  } on PlatformException catch (e) {
    if (e.code == 'CANCELED') throw LoginCanceled();
    if (kDebugMode) {
      debugPrint('[KakaoLogin] SDK failed: platformException');
    }
    throw const ApiException('카카오 로그인을 시작하지 못했어요. 앱 등록 설정을 확인해 주세요.');
  } on KakaoException catch (e) {
    if (e is KakaoClientException && e.reason == ClientErrorCause.cancelled) {
      throw LoginCanceled();
    }
    if (kDebugMode) {
      // Do not print the exception, redirect URL, description or credentials.
      final code = switch (e) {
        KakaoAuthException() => e.error.name,
        KakaoApiException() => e.code.name,
        KakaoClientException() => e.reason.name,
        _ => 'unknown',
      };
      debugPrint('[KakaoLogin] SDK failed: $code');
    }
    throw const ApiException('카카오 로그인에 실패했어요. 연결 상태와 앱 등록 설정을 확인해 주세요.');
  }
}
