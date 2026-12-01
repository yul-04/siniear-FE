import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../api/api_client.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import '../auth/activity_region.dart';
import '../auth/onboarding_pages.dart';
import 'profile_repository.dart';
import 'profile_photo_picker.dart';
import 'profile_appearance_page.dart';

class ManualProfilePage extends StatefulWidget {
  const ManualProfilePage({
    super.key,
    required this.repository,
    this.pickPhoto,
    this.regionLabel,
    this.editing = false,
    this.openAppearanceOnStart = false,
    this.backLabel,
  });
  final ProfileRepository repository;
  final Future<ProfilePhoto?> Function()? pickPhoto;
  final String? regionLabel;
  final bool editing;
  final bool openAppearanceOnStart;
  final String? backLabel;
  @override
  State<ManualProfilePage> createState() => _ManualProfilePageState();
}

class _ManualProfilePageState extends State<ManualProfilePage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _nickname = TextEditingController(),
      _intro = TextEditingController(),
      _experience = TextEditingController(),
      _job = TextEditingController(),
      _interests = TextEditingController(),
      _goals = TextEditingController();
  ProfileData? _data;
  ActivityRegion? _region;
  String? _age;
  String _nameMode = 'nickname', _avatar = 'default';
  String? _photoId;
  Uint8List? _photoBytes;
  ProfilePhoto? _pendingPhoto;
  bool _loading = true,
      _saving = false,
      _picking = false,
      _allowExit = false,
      _conflict = false,
      _applying = false;
  String? _error;
  bool _openedAppearance = false;
  bool get _busy => _saving || _picking;
  bool get _locked => _busy || widget.repository.hasPendingSave;
  bool get _dirty =>
      _data != null &&
      (widget.repository.requiresSave ||
          _pendingPhoto != null ||
          _draft.changes(_data!).isNotEmpty);
  @override
  void initState() {
    super.initState();
    for (final c in [
      _name,
      _nickname,
      _intro,
      _experience,
      _job,
      _interests,
      _goals,
    ]) {
      c.addListener(() {
        if (mounted && !_loading && !_applying) setState(() {});
      });
    }
    _load();
  }

  void _apply(ProfileData data) {
    _applying = true;
    _data = data;
    _name.text = data.name ?? '';
    _nickname.text = widget.editing
        ? data.nickname
        : data.nickname == data.displayName
        ? ''
        : data.nickname;
    _intro.text = data.text('intro');
    _experience.text = data.text('experience');
    _job.text = data.text('job_title');
    _interests.text = data.list('interests').join(', ');
    _goals.text = data.list('activity_goals').join('\n');
    _age = data.text('age_band').isEmpty ? null : data.text('age_band');
    _nameMode = data.name == null
        ? 'nickname'
        : (data.text('card_name_mode').isEmpty
              ? 'nickname'
              : data.text('card_name_mode'));
    _avatar = data.text('avatar_key').isEmpty
        ? 'default'
        : data.text('avatar_key');
    _photoId = data.values['photo_id'] as String?;
    _region =
        ActivityRegions.forCode(data.regionCode) ??
        ActivityRegion(
          data.regionCode,
          widget.regionLabel ?? '현재 활동 지역',
          province: '현재 활동 지역',
          provinceLabel: '',
        );
    _pendingPhoto = null;
    _applying = false;
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await widget.repository.load();
      Uint8List? photo;
      String? error;
      if (data.values['photo_id'] is String) {
        try {
          photo = await widget.repository.photo(
            data.values['photo_id'] as String,
          );
        } on ApiException catch (e) {
          error = e.message;
        } on Object {
          error = '프로필 사진을 불러오지 못했어요. 다시 선택할 수 있어요.';
        }
      }
      if (!mounted) return;
      setState(() {
        _apply(data);
        _photoBytes = photo;
        _loading = false;
        _error = error;
        _conflict = false;
      });
      if (widget.openAppearanceOnStart && !_openedAppearance) {
        _openedAppearance = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _pickAvatar();
        });
      }
      if (widget.pickPhoto == null &&
          !kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android) {
        try {
          final recovered = await recoverProfilePhoto();
          if (recovered != null && mounted) {
            setState(() {
              _pendingPhoto = recovered;
              _photoBytes = recovered.bytes;
              _photoId = null;
            });
          }
        } on Object {
          /* No pending picker result; the form remains usable. */
        }
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e is ApiException
              ? e.message
              : '프로필을 불러오지 못했어요. 다시 시도해 주세요.';
        });
      }
    }
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _nickname,
      _intro,
      _experience,
      _job,
      _interests,
      _goals,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> _items(String value) => value
      .split(RegExp(r'[,\n]'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  String? _optional(String value) => value.trim().isEmpty ? null : value.trim();
  ProfileDraft get _draft => ProfileDraft({
    if (_name.text.trim().isNotEmpty && _name.text.trim() != _data!.name)
      'name': _name.text.trim(),
    'nickname': _nickname.text.trim().isEmpty
        ? _data!.nickname
        : _nickname.text.trim(),
    'card_name_mode': _nameMode,
    'age_band': _age,
    'intro': _optional(_intro.text),
    'experience': _optional(_experience.text),
    'job_title': _optional(_job.text),
    'interests': _items(_interests.text),
    'activity_goals': _items(_goals.text),
    'region_code': _region!.code,
    'avatar_key': _avatar,
    'photo_id': _photoId,
  }, photo: _pendingPhoto);
  String? _listError(String? value) {
    final items = _items(value ?? '');
    if (items.length > 20) return '20개 이하로 입력해 주세요.';
    if (items.any((s) => s.runes.length > 50)) {
      return '한 항목은 50자 이내로 입력하고 쉼표나 줄바꿈으로 나눠 주세요.';
    }
    return null;
  }

  Future<void> _back() async {
    if (_busy) return;
    if (_dirty) {
      final exit = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('작성 중인 내용을 나갈까요?'),
          content: const Text('저장하지 않은 내용은 사라져요.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('계속 작성'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('나가기'),
            ),
          ],
        ),
      );
      if (exit != true || !mounted) return;
    }
    setState(() => _allowExit = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.maybePop(context);
    });
  }

  Future<void> _save() async {
    if (_busy || _data == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    // Offscreen fields in ListView can be unmounted, so also validate their controllers.
    final interestsError = _listError(_interests.text);
    final goalsError = _listError(_goals.text);
    final nameError =
        _name.text.trim().isEmpty &&
            (_data!.name != null || _nameMode == 'name')
        ? '이름을 입력해 주세요.'
        : null;
    final issue =
        nameError ??
        (interestsError != null
            ? '관심사: $interestsError'
            : goalsError != null
            ? '앞으로 하고 싶은 일: $goalsError'
            : null);
    final valid = _form.currentState!.validate();
    if (issue != null || !valid) {
      if (issue != null) {
        setState(() => _error = issue);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(issue)));
      }
      return;
    }
    if (!_dirty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('변경된 내용이 없어요.')));
      return;
    }
    final draft = _draft;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await widget.repository.save(_data!, draft);
      if (!mounted) return;
      final message = widget.repository.isLocal
          ? '미리보기에 저장했어요. 서버에는 전송하지 않았어요.'
          : '프로필을 저장했어요.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      if (Navigator.canPop(context)) {
        setState(() {
          _saving = false;
          _allowExit = true;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.pop(context, saved);
        });
      } else {
        setState(() {
          _apply(saved);
          _saving = false;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _conflict = e is ApiException && e.status == 409;
          _error = _conflict
              ? widget.repository.requiresSave && e is ApiException
                    ? e.message
                    : '다른 곳에서 프로필이 변경됐어요. 입력을 유지했으니 최신 내용을 다시 확인해 주세요.'
              : e is ApiException
              ? e.message
              : '저장하지 못했어요. 입력한 내용을 유지했으니 다시 시도해 주세요.';
        });
        if (widget.repository.requiresSave) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_error!),
              action: _conflict
                  ? SnackBarAction(label: '최신 정보 확인', onPressed: _reload)
                  : null,
            ),
          );
        }
      }
    }
  }

  Future<void> _reload() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('최신 프로필을 불러올까요?'),
        content: const Text('현재 입력한 내용 대신 서버에 저장된 내용을 표시해요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('계속 작성'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('불러오기'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await _load();
  }

  Future<void> _pickAvatar() async {
    if (_locked) return;
    setState(() => _picking = true);
    final selected = await Navigator.push<ProfileAppearance>(
      context,
      MaterialPageRoute<ProfileAppearance>(
        settings: const RouteSettings(name: '/profile/appearance'),
        builder: (_) => ProfileAppearancePage(
          initial: ProfileAppearance(
            avatar: _avatar,
            photoId: _photoId,
            bytes: _photoBytes,
            photo: _pendingPhoto,
          ),
          pickPhoto: widget.pickPhoto,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      _picking = false;
      if (selected != null) {
        _avatar = selected.avatar;
        _photoId = selected.photoId;
        _photoBytes = selected.bytes;
        _pendingPhoto = selected.photo;
      }
    });
  }

  Future<void> _pickAge() async {
    final value = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('연령대 선택', style: SiniearTypography.formMedium),
            ),
            for (final age in {
              '선택하지 않음',
              '50대 이하',
              '60대',
              '70대',
              '80대',
              '90대 이상',
              if (_age != null) _age!,
            })
              ListTile(
                title: Text(age, style: SiniearTypography.formRegular),
                onTap: () => Navigator.pop(context, age),
              ),
          ],
        ),
      ),
    );
    if (value != null && mounted) {
      setState(() => _age = value == '선택하지 않음' ? null : value);
    }
  }

  Future<void> _pickRegion() async {
    var selected = _region!;
    final regions = [
      ...ActivityRegions.seoul,
      if (ActivityRegions.forCode(selected.code) == null) selected,
    ];
    final result = await Navigator.push<ActivityRegion>(
      context,
      MaterialPageRoute(
        builder: (context) => StatefulBuilder(
          builder: (context, setLocal) => RegionSelectionPage(
            selected: selected,
            regions: regions,
            onChanged: (value) => setLocal(() => selected = value),
            onBack: () => Navigator.pop(context),
            onStart: () => Navigator.pop(context, selected),
            confirmLabel: '이 지역으로 설정하기',
            backLabel: '프로필 작성',
          ),
        ),
      ),
    );
    if (result != null && mounted) setState(() => _region = result);
  }

  Widget _avatarWidget() {
    if (_photoBytes != null) {
      return SiniearProfileAvatar(image: MemoryImage(_photoBytes!));
    }
    if (_avatar == 'leaf') {
      return ClipOval(
        child: ColoredBox(
          color: SiniearColors.tint,
          child: SvgPicture.asset(
            'assets/icons/meeting_leaf.svg',
            width: 64,
            height: 64,
          ),
        ),
      );
    }
    return const SiniearProfileAvatar();
  }

  Widget _choice(String label, String value, bool enabled) => Expanded(
    child: OutlinedButton(
      onPressed: _locked || !enabled
          ? null
          : () => setState(() => _nameMode = value),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 56),
        backgroundColor: _nameMode == value
            ? SiniearColors.tint
            : SiniearColors.background,
        side: BorderSide(
          color: _nameMode == value
              ? SiniearColors.primary
              : SiniearColors.border,
        ),
        textStyle: SiniearTypography.formRegular,
        shape: const RoundedRectangleBorder(borderRadius: SiniearRadii.field),
      ),
      child: Semantics(selected: _nameMode == value, child: Text(label)),
    ),
  );
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _allowExit || (!_busy && !_dirty),
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) _back();
    },
    child: Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _data == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error ?? '프로필을 불러오지 못했어요.'),
                          const SizedBox(height: 16),
                          SiniearButton(label: '다시 불러오기', onPressed: _load),
                        ],
                      ),
                    ),
                  )
                : Form(
                    key: _form,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: _busy ? null : _back,
                            style: TextButton.styleFrom(
                              textStyle: SiniearTypography.formRegular,
                              foregroundColor: SiniearColors.text,
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 24),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              widget.backLabel ??
                                  (widget.editing
                                      ? '‹  내 프로필로 돌아가기'
                                      : '‹  홈으로 돌아가기'),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.editing ? '프로필 수정' : '프로필 작성',
                          style: SiniearTypography.formTitle,
                        ),
                        const SizedBox(height: 16),
                        SiniearSurface(
                          color: SiniearColors.soft,
                          bordered: false,
                          onTap: _locked ? null : _pickAvatar,
                          minHeight: 96,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _avatarWidget(),
                              const SizedBox(width: 16),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '프로필 사진',
                                      style: SiniearTypography.formRegular,
                                    ),
                                    SizedBox(height: 8),
                                    Text(
                                      '캐릭터·사진 선택',
                                      style: SiniearTypography.formRegular,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        SiniearProfileField(
                          label: '이름',
                          controller: _name,
                          hintText: '이름을 입력해 주세요',
                          maxLength: 100,
                          enabled: !_locked,
                        ),
                        const SizedBox(height: 16),
                        SiniearProfileField(
                          label: widget.editing ? '닉네임' : '닉네임 (선택)',
                          hintText: '닉네임을 입력해 주세요',
                          controller: _nickname,
                          maxLength: 100,
                          enabled: !_locked,
                        ),
                        const SizedBox(height: 16),
                        _ChoiceField(
                          label: '연령대 (선택)',
                          value: _age ?? '선택하지 않음',
                          onPressed: _locked ? null : _pickAge,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          '명함에 표시할 이름',
                          style: SiniearTypography.formMedium,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            _choice('닉네임', 'nickname', true),
                            const SizedBox(width: 16),
                            _choice('이름', 'name', _name.text.trim().isNotEmpty),
                          ],
                        ),
                        if (_name.text.trim().isEmpty) ...[
                          const SizedBox(height: 8),
                          const Text(
                            '현재 이름 정보가 없어 닉네임으로 표시해요.',
                            style: SiniearTypography.formRegular,
                          ),
                        ],
                        const SizedBox(height: 16),
                        SiniearProfileField(
                          label: widget.editing
                              ? '나를 소개하는 한마디'
                              : '나를 소개하는 한마디 (선택)',
                          hintText: '나를 소개하는 한마디를 적어 주세요',
                          controller: _intro,
                          multiline: true,
                          maxLength: 500,
                          enabled: !_locked,
                        ),
                        const SizedBox(height: 16),
                        SiniearProfileField(
                          label: widget.editing ? '기존 약력' : '기존 약력 (선택)',
                          hintText: '해오신 일을 편하게 적어 주세요',
                          controller: _experience,
                          multiline: true,
                          maxLength: 500,
                          enabled: !_locked,
                        ),
                        const SizedBox(height: 16),
                        SiniearProfileField(
                          label: widget.editing ? '직무' : '직무 (선택)',
                          hintText: '경험한 직무를 적어 주세요',
                          controller: _job,
                          maxLength: 100,
                          enabled: !_locked,
                        ),
                        const SizedBox(height: 16),
                        SiniearProfileField(
                          label: widget.editing ? '관심사' : '관심사 (선택)',
                          hintText: '좋아하는 활동을 적어 주세요',
                          controller: _interests,
                          validator: _listError,
                          enabled: !_locked,
                        ),
                        const SizedBox(height: 16),
                        SiniearProfileField(
                          label: widget.editing
                              ? '은퇴 후 하고 싶은 일'
                              : '앞으로 하고 싶은 일 (선택)',
                          hintText: '앞으로 해보고 싶은 일을 적어 주세요',
                          controller: _goals,
                          multiline: true,
                          validator: _listError,
                          enabled: !_locked,
                        ),
                        const SizedBox(height: 16),
                        _ChoiceField(
                          label: '활동 지역',
                          value: _region!.label,
                          onPressed: _locked ? null : _pickRegion,
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 16),
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              _error!,
                              style: SiniearTypography.formRegular.copyWith(
                                color: SiniearColors.danger,
                              ),
                            ),
                          ),
                          if (_conflict)
                            TextButton(
                              onPressed: _reload,
                              child: const Text('최신 프로필 불러오기'),
                            ),
                        ],
                      ],
                    ),
                  ),
          ),
        ),
      ),
      bottomNavigationBar: _loading || _data == null
          ? null
          : Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: SafeArea(
                top: false,
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 16,
                      ),
                      child: SiniearButton(
                        label: '프로필 저장',
                        formTypography: true,
                        isLoading: _saving,
                        onPressed: _busy ? null : _save,
                      ),
                    ),
                  ),
                ),
              ),
            ),
    ),
  );
}

class _ChoiceField extends StatelessWidget {
  const _ChoiceField({
    required this.label,
    required this.value,
    required this.onPressed,
  });
  final String label, value;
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
          padding: const EdgeInsets.all(15),
          textStyle: SiniearTypography.formRegular,
          shape: const RoundedRectangleBorder(borderRadius: SiniearRadii.field),
        ),
        child: Text(value),
      ),
    ],
  );
}
