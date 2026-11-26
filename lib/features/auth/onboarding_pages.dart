import 'package:flutter/material.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/profile_components.dart';
import 'activity_region.dart';

class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({
    super.key,
    required this.onSubmit,
    required this.onBackToLogin,
    this.isSaving = false,
    this.error,
    this.initialName = '',
    this.initialRegion,
    this.startWithRegion = false,
    this.regions = ActivityRegions.seoul,
  });
  final Future<void> Function(String name, ActivityRegion region) onSubmit;
  final VoidCallback onBackToLogin;
  final bool isSaving;
  final String? error;
  final String initialName;
  final ActivityRegion? initialRegion;
  final bool startWithRegion;
  final List<ActivityRegion> regions;
  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initialName);
  late bool _regionStep = widget.startWithRegion;
  late ActivityRegion? _region =
      widget.initialRegion ??
      (widget.startWithRegion ? ActivityRegions.dongjak : null);
  bool _submitting = false;
  bool get _busy => widget.isSaving || _submitting;
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _back() {
    if (_busy) return;
    if (_regionStep) {
      setState(() => _regionStep = false);
    } else {
      widget.onBackToLogin();
    }
  }

  void _next() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _region ??= widget.regions.firstWhere(
        (r) => r.code == '11590',
        orElse: () => widget.regions.first,
      );
      _regionStep = true;
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (_name.text.trim().isEmpty) {
      setState(() => _regionStep = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _form.currentState?.validate();
      });
      return;
    }
    setState(() => _submitting = true);
    try {
      await widget.onSubmit(_name.text.trim(), _region!);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) _back();
    },
    child: _regionStep
        ? RegionSelectionPage(
            selected: _region ?? ActivityRegions.dongjak,
            regions: widget.regions,
            onChanged: (value) => setState(() => _region = value),
            onBack: _back,
            onStart: _submit,
            isSaving: _busy,
            error: widget.error,
          )
        : ProfileSetupPage(
            formKey: _form,
            nameController: _name,
            region: _region,
            onNext: _next,
            onBack: _back,
            isSaving: _busy,
          ),
  );
}

/// L03: collect the profile display name; save only after region confirmation.
class ProfileSetupPage extends StatelessWidget {
  const ProfileSetupPage({
    super.key,
    required this.formKey,
    required this.nameController,
    required this.onNext,
    required this.onBack,
    this.region,
    this.isSaving = false,
  });
  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final VoidCallback onNext;
  final VoidCallback onBack;
  final ActivityRegion? region;
  final bool isSaving;
  @override
  Widget build(BuildContext context) => _OnboardingLayout(
    backLabel: '로그인으로 돌아가기',
    title: '이름과 활동 지역을\n알려주세요',
    onBack: isSaving ? null : onBack,
    footerLabel: '활동 지역 선택하기',
    onContinue: isSaving ? null : onNext,
    note: '프로필 사진과 자기소개는 나중에 채워도 돼요',
    content: [
      const SiniearSurface(
        color: SiniearColors.tint,
        bordered: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('카카오 계정 연결 완료', style: SiniearTypography.formMedium),
            SizedBox(height: 16),
            Text(
              '이름을 입력하고 활동 지역을 선택해 주세요',
              style: SiniearTypography.formRegular,
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      Form(
        key: formKey,
        child: SiniearTextField(
          label: '이름',
          hintText: '이름을 입력해 주세요',
          hintStyle: SiniearTypography.formRegular,
          controller: nameController,
          enabled: !isSaving,
          maxLength: 100,
          counterText: '',
          textInputAction: TextInputAction.next,
          onFieldSubmitted: (_) => onNext(),
          validator: (value) =>
              (value ?? '').trim().isEmpty ? '이름을 입력해 주세요.' : null,
        ),
      ),
      const SizedBox(height: 24),
      _SelectionField(
        label: '활동 지역',
        value: region?.label ?? '지역을 선택해 주세요',
        onPressed: isSaving ? null : onNext,
      ),
      const SizedBox(height: 24),
      const Text(
        '선택한 지역을 기준으로 가까운 모임을 보여드려요',
        style: SiniearTypography.formRegular,
      ),
    ],
  );
}

/// L04: region changes remain local until the final action is confirmed.
class RegionSelectionPage extends StatelessWidget {
  const RegionSelectionPage({
    super.key,
    required this.selected,
    required this.onChanged,
    required this.onBack,
    required this.onStart,
    this.regions = ActivityRegions.seoul,
    this.isSaving = false,
    this.error,
    this.confirmLabel = '이 지역으로 시작하기',
    this.backLabel = '이름과 활동 지역 설정',
  });
  final ActivityRegion selected;
  final List<ActivityRegion> regions;
  final ValueChanged<ActivityRegion> onChanged;
  final VoidCallback onBack;
  final VoidCallback onStart;
  final bool isSaving;
  final String? error;
  final String confirmLabel;
  final String backLabel;
  Future<void> _choose(BuildContext context, {required bool province}) async {
    final candidates = province
        ? {
            for (final region in regions) region.province: region,
          }.values.toList()
        : regions.where((r) => r.province == selected.province).toList();
    final result = await showModalBottomSheet<ActivityRegion>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .65,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  province ? '시 / 도 선택' : '시 / 군 / 구 선택',
                  style: SiniearTypography.formMedium,
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: candidates.length,
                  itemBuilder: (context, index) {
                    final item = candidates[index];
                    final checked = province
                        ? item.province == selected.province
                        : item.code == selected.code;
                    return ListTile(
                      title: Text(
                        province ? item.province : item.district,
                        style: SiniearTypography.formRegular,
                      ),
                      selected: checked,
                      selectedTileColor: SiniearColors.tint,
                      trailing: checked
                          ? const Icon(
                              Icons.check,
                              color: SiniearColors.primary,
                            )
                          : null,
                      onTap: () => Navigator.pop(context, item),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (result == null || !context.mounted) return;
    if (province && result.province == selected.province) return;
    onChanged(result);
  }

  @override
  Widget build(BuildContext context) => _OnboardingLayout(
    backLabel: backLabel,
    title: '활동 지역 선택',
    onBack: isSaving ? null : onBack,
    footerLabel: confirmLabel,
    onContinue: isSaving ? null : onStart,
    isLoading: isSaving,
    note: '지역은 내 프로필에서 다시 변경할 수 있어요',
    content: [
      const Text('주로 활동할 지역을 선택해 주세요', style: SiniearTypography.formRegular),
      const SizedBox(height: 24),
      _SelectionField(
        label: '시 / 도',
        value: selected.province,
        onPressed: isSaving ? null : () => _choose(context, province: true),
      ),
      const SizedBox(height: 24),
      _SelectionField(
        label: '시 / 군 / 구',
        value: selected.district,
        onPressed: isSaving ? null : () => _choose(context, province: false),
      ),
      const SizedBox(height: 24),
      SiniearSurface(
        color: SiniearColors.tint,
        bordered: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(selected.label, style: SiniearTypography.formMedium),
            const SizedBox(height: 16),
            const Text(
              '이 지역의 이웃과 모임을 만나보세요',
              style: SiniearTypography.formRegular,
            ),
          ],
        ),
      ),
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
    ],
  );
}

class _SelectionField extends StatelessWidget {
  const _SelectionField({
    required this.label,
    required this.value,
    required this.onPressed,
  });
  final String label;
  final String value;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: SiniearTypography.formRegular),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 56),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          shape: const RoundedRectangleBorder(borderRadius: SiniearRadii.field),
          textStyle: SiniearTypography.formRegular,
        ),
        child: Text(value),
      ),
    ],
  );
}

class _OnboardingLayout extends StatelessWidget {
  const _OnboardingLayout({
    required this.backLabel,
    required this.title,
    required this.onBack,
    required this.content,
    required this.note,
    required this.footerLabel,
    required this.onContinue,
    this.isLoading = false,
  });
  final String backLabel, title, note, footerLabel;
  final VoidCallback? onBack, onContinue;
  final List<Widget> content;
  final bool isLoading;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: onBack,
                          style: TextButton.styleFrom(
                            foregroundColor: SiniearColors.text,
                            textStyle: SiniearTypography.formRegular,
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 24),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text('‹  $backLabel'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(title, style: SiniearTypography.formTitle),
                      const SizedBox(height: 24),
                      ...content,
                    ],
                  ),
                ),
              ),
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: Text(
                      note,
                      style: SiniearTypography.formRegular.copyWith(
                        color: SiniearColors.navInactive,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    bottomNavigationBar: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: SiniearButton(
                label: footerLabel,
                formTypography: true,
                isLoading: isLoading,
                onPressed: onContinue,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
