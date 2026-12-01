import 'package:flutter/material.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';
import 'app.dart';
import 'api/api_config.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/auth_gate.dart';
import 'features/auth/kakao_login.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  const key = String.fromEnvironment('KAKAO_NATIVE_APP_KEY');
  final config = ApiConfig.fromEnvironment();
  if (config.token.isEmpty) {
    if (key.isNotEmpty && supportsKakaoLogin) {
      KakaoSdk.init(nativeAppKey: key, loggingEnabled: false);
    }
    final auth = AuthController(
      config: config,
      store: SecureSessionStore(config.origin),
      kakaoSignIn: signInWithKakao,
    );
    runApp(
      AuthGate(
        controller: auth,
        loginConfigured: key.isNotEmpty && supportsKakaoLogin,
        signedInBuilder: (client) => SiniearApp(
          key: ValueKey(client.config.userId),
          apiConfig: client.config,
          apiClient: client,
          showFirstVisitHome: auth.createdProfileThisSession,
          nickname: auth.nickname,
          onProfileSaved: (profile) => auth.updateProfileDetails(
            seniorId: profile.id,
            nickname: profile.nickname,
            regionCode: profile.regionCode,
          ),
        ),
      ),
    );
    return;
  }
  runApp(SiniearApp(apiConfig: config));
}
