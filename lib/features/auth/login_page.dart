import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/profile_components.dart';

/// L02: the screen before opening Kakao's own account/consent flow.
class LoginPage extends StatelessWidget {
  const LoginPage({
    super.key,
    required this.onLogin,
    this.isLoading = false,
    this.error,
    this.onPreview,
  });
  final VoidCallback? onLogin;
  final bool isLoading;
  final String? error;
  final VoidCallback? onPreview;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            children: [
              GestureDetector(
                onLongPress: onPreview,
                behavior: HitTestBehavior.opaque,
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '신이어 · 우리 동네 이웃과 함께',
                      style: SiniearTypography.formRegular,
                    ),
                    SizedBox(height: 8),
                    Text('로그인', style: SiniearTypography.formTitle),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const SiniearSurface(
                key: ValueKey('login-introduction'),
                color: SiniearColors.tint,
                bordered: false,
                minHeight: 112,
                child: Text(
                  '믿을 수 있는 이웃과\n함께 시작해요',
                  style: SiniearTypography.formMedium,
                ),
              ),
              const SizedBox(height: 24),
              const _LoginLogo(),
              const SizedBox(height: 24),
              const Text(
                '카카오 계정으로 간편하게 시작해요',
                textAlign: TextAlign.center,
                style: SiniearTypography.formRegular,
              ),
              const SizedBox(height: 16),
              KakaoLoginButton(onPressed: onLogin, isLoading: isLoading),
              if (error != null) ...[
                const SizedBox(height: 16),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error!,
                    style: SiniearTypography.formRegular.copyWith(
                      color: SiniearColors.danger,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              const SiniearSurface(
                key: ValueKey('login-first-use'),
                color: SiniearColors.tint,
                bordered: false,
                minHeight: 128,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('처음 이용하시나요?', style: SiniearTypography.formMedium),
                    SizedBox(height: 8),
                    Text(
                      '카카오로 시작한 뒤\n실명 인증과 지역 설정을 진행해요',
                      style: SiniearTypography.formRegular,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class KakaoLoginButton extends StatelessWidget {
  const KakaoLoginButton({
    super.key,
    required this.onPressed,
    this.isLoading = false,
  });
  final VoidCallback? onPressed;
  final bool isLoading;
  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: isLoading ? null : onPressed,
    style: FilledButton.styleFrom(
      minimumSize: const Size(double.infinity, 56),
      backgroundColor: SiniearColors.kakao,
      disabledBackgroundColor: SiniearColors.kakao,
      foregroundColor: SiniearColors.text,
      disabledForegroundColor: SiniearColors.text,
      textStyle: SiniearTypography.formRegular,
      shape: const RoundedRectangleBorder(borderRadius: SiniearRadii.field),
    ),
    child: isLoading
        ? Semantics(
            label: '로그인 처리 중',
            liveRegion: true,
            child: const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: SiniearColors.text,
              ),
            ),
          )
        : Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              SvgPicture.asset(
                'assets/icons/kakao_symbol.svg',
                width: 20,
                height: 20,
                excludeFromSemantics: true,
              ),
              const Text('카카오 로그인'),
            ],
          ),
  );
}

class _LoginLogo extends StatelessWidget {
  const _LoginLogo();
  @override
  Widget build(BuildContext context) => AspectRatio(
    key: const ValueKey('login-logo'),
    aspectRatio: 640 / 360,
    child: Opacity(
      opacity: 0.12,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: 352,
          height: 198,
          child: Stack(
            children: [
              // Export the L02 instance at its actual size to retain Figma's stroke width.
              Positioned(
                left: 12.56751,
                top: 5.63571,
                child: SvgPicture.asset(
                  'assets/icons/siniear_login_logo.svg',
                  width: 318.297,
                  height: 173.154,
                  excludeFromSemantics: true,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
