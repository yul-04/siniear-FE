import 'package:flutter/material.dart';
import 'onboarding_pages.dart';
import 'activity_region.dart';
import 'login_page.dart';

/// Local review only; never creates a server account or profile.
class OnboardingPreviewPage extends StatefulWidget {
  const OnboardingPreviewPage({
    super.key,
    this.startWithRegion = false,
    this.completedBuilder,
  });
  final Widget Function(String name, ActivityRegion region)? completedBuilder;
  final bool startWithRegion;
  @override
  State<OnboardingPreviewPage> createState() => _OnboardingPreviewPageState();
}

class _OnboardingPreviewPageState extends State<OnboardingPreviewPage> {
  bool _login = false;
  String? _completedName;
  ActivityRegion? _completedRegion;
  @override
  Widget build(BuildContext context) =>
      _completedName != null && widget.completedBuilder != null
      ? widget.completedBuilder!(_completedName!, _completedRegion!)
      : _login
      ? LoginPage(onLogin: () => setState(() => _login = false))
      : OnboardingFlow(
          startWithRegion: widget.startWithRegion,
          initialName: widget.startWithRegion ? '햇살산책' : '',
          initialRegion: widget.startWithRegion
              ? ActivityRegions.dongjak
              : null,
          onBackToLogin: () => setState(() => _login = true),
          onSubmit: (name, region) async {
            if (widget.completedBuilder != null) {
              setState(() {
                _completedName = name;
                _completedRegion = region;
              });
              return;
            }
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('미리보기에서 입력을 확인했어요. 서버에는 저장하지 않았어요.'),
              ),
            );
          },
        );
}
