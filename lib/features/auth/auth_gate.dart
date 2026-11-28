import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import '../../api/api_client.dart';
import '../../design_system/design_system.dart';
import 'auth_controller.dart';
import 'login_page.dart';
import 'onboarding_pages.dart';
import 'session_scope.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.controller,
    required this.loginConfigured,
    required this.signedInBuilder,
    this.previewBuilder,
  });
  final AuthController controller;
  final bool loginConfigured;
  final Widget Function(ApiClient) signedInBuilder;
  final WidgetBuilder? previewBuilder;
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  ApiClient? _appClient;
  bool _preview = false;
  Future<void> _logout() async {
    await widget.controller.logout();
    if (mounted) setState(() => _preview = false);
  }

  @override
  void initState() {
    super.initState();
    widget.controller.restore();
  }

  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final auth = widget.controller;
      if (_preview) {
        return SessionScope(
          onLogout: _logout,
          child: widget.previewBuilder!(context),
        );
      }
      if (auth.status == AuthStatus.ready) {
        _appClient ??= ApiClient(
          auth.config,
          configProvider: () => auth.config,
          onUnauthorized: auth.refresh,
          onAuthenticationRejected: auth.clearSession,
        );
        return SessionScope(
          onLogout: _logout,
          child: widget.signedInBuilder(_appClient!),
        );
      }
      // The signed-in app owns and closes this client when its subtree unmounts.
      _appClient = null;
      return MaterialApp(
        theme: SiniearTheme.light,
        debugShowCheckedModeBanner: false,
        locale: const Locale('ko', 'KR'),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('ko', 'KR')],
        home: auth.status == AuthStatus.signedOut
            ? LoginPage(
                onLogin: widget.loginConfigured ? auth.login : null,
                isLoading: auth.busy,
                error:
                    auth.error ??
                    (widget.loginConfigured ? null : '카카오 로그인 연결을 준비하고 있어요.'),
                onPreview: widget.previewBuilder == null
                    ? null
                    : () => setState(() => _preview = true),
              )
            : auth.status == AuthStatus.profileRequired
            ? OnboardingFlow(
                onBackToLogin: auth.clearSession,
                onSubmit: (name, region) =>
                    auth.createProfile(name, region.code),
                isSaving: auth.busy,
                error: auth.error,
              )
            : Scaffold(
                body: SafeArea(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: auth.status == AuthStatus.restoring
                          ? const CircularProgressIndicator()
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  '신이어',
                                  style: SiniearTypography.title,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  auth.error ?? '연결 상태를 확인해 주세요.',
                                  style: SiniearTypography.regular,
                                ),
                                const SizedBox(height: 24),
                                SiniearButton(
                                  label: '다시 연결하기',
                                  onPressed: auth.busy ? null : auth.restore,
                                ),
                                TextButton(
                                  onPressed: auth.busy
                                      ? null
                                      : auth.clearSession,
                                  child: const Text('로그인 화면으로 돌아가기'),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
      );
    },
  );
}
