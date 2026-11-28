import 'package:flutter/material.dart';
import '../../design_system/design_system.dart';
import '../auth/session_scope.dart';

Future<void> openSettings(BuildContext context) => Navigator.push<void>(
  context,
  MaterialPageRoute<void>(
    settings: const RouteSettings(name: '/settings'),
    builder: (_) => const SettingsPage(),
  ),
);

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _busy = false;
  String? _error;
  Future<void> _logout(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on Object {
      if (mounted) setState(() => _error = '로그아웃하지 못했어요. 다시 시도해 주세요.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.maybeOf(context);
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: _busy
                          ? null
                          : () => Navigator.maybePop(context),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 24),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        foregroundColor: SiniearColors.text,
                        textStyle: SiniearTypography.formRegular,
                      ),
                      child: const Text('‹  이전 화면으로'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text('설정', style: SiniearTypography.formTitle),
                  const SizedBox(height: 24),
                  SiniearButton(
                    label: '로그아웃',
                    formTypography: true,
                    variant: SiniearButtonVariant.secondary,
                    isLoading: _busy,
                    onPressed: session == null
                        ? null
                        : () => _logout(session.onLogout),
                  ),
                  if (session == null) ...[
                    const SizedBox(height: 16),
                    const Text(
                      '로그인하지 않은 미리보기 화면이에요.',
                      style: SiniearTypography.formRegular,
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _error!,
                        style: SiniearTypography.formRegular,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
