import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../api/api_client.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import 'manual_profile_page.dart';
import 'profile_repository.dart';
import '../card_book/card_qr_page.dart';
import 'personal_card_repository.dart';
import 'card_visibility_page.dart';

/// N03-A/B/C are one editor with three selectable presentation styles.
class PersonalCardPage extends StatefulWidget {
  const PersonalCardPage({
    super.key,
    required this.profiles,
    required this.cards,
    this.onProfileSaved,
    this.initialStyle,
    this.regionLabel,
    this.openVisibilityOnStart = false,
  });
  final ProfileRepository profiles;
  final PersonalCardRepository cards;
  final ValueChanged<ProfileData>? onProfileSaved;
  final SiniearPersonalCardStyle? initialStyle;
  final String? regionLabel;
  final bool openVisibilityOnStart;
  @override
  State<PersonalCardPage> createState() => _PersonalCardPageState();
}

class _PersonalCardPageState extends State<PersonalCardPage> {
  ProfileData? _profile;
  PersonalCard? _card;
  late PersonalCardSettings _settings = PersonalCardSettings(
    style: widget.initialStyle ?? SiniearPersonalCardStyle.basic,
  );
  late PersonalCardSettings _baseline = _settings;
  Uint8List? _photo;
  bool _loading = true,
      _saving = false,
      _editing = false,
      _allowExit = false,
      _conflict = false,
      _loadFailed = false;
  String? _error, _photoError;
  bool _openedVisibility = false;
  bool get _busy => _loading || _saving || _editing;
  bool get _dirty => !_settings.sameAs(_baseline);
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool reset = true}) async {
    setState(() {
      _loading = true;
      _error = null;
      _photoError = null;
      _loadFailed = false;
    });
    try {
      final results = await Future.wait<Object?>([
        widget.profiles.load(),
        widget.cards.load(),
      ]);
      if (!mounted) return;
      final profile = results[0] as ProfileData;
      final card = results[1] as PersonalCard?;
      if (!reset &&
          (_card?.id != card?.id || _card?.version != card?.version)) {
        throw const ApiException(
          '명함이 변경됐어요. 현재 선택을 유지했으니 최신 명함을 확인해 주세요.',
          status: 409,
        );
      }
      setState(() {
        _profile = profile;
        _card = card;
        _photo = null;
        if (reset) {
          _settings = card?.settings ?? _baseline;
          _baseline = _settings;
        }
        _conflict = false;
      });
      if (_content.text('photo_url').isNotEmpty) {
        try {
          final bytes = card == null
              ? (profile.text('photo_id').isEmpty
                    ? null
                    : await widget.profiles.photo(profile.text('photo_id')))
              : await widget.cards.photo(card, profile: profile);
          if (mounted) setState(() => _photo = bytes);
        } on Object {
          if (mounted) setState(() => _photoError = '사진을 불러오지 못했어요. 다시 불러오기');
        }
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _loadFailed = true;
          _conflict = e is ApiException && e.status == 409;
          _error = e is ApiException ? e.message : '명함을 불러오지 못했어요. 다시 시도해 주세요.';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    if (mounted &&
        !_loadFailed &&
        widget.openVisibilityOnStart &&
        !_openedVisibility) {
      _openedVisibility = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _visibility();
      });
    }
  }

  Future<void> _visibility() async {
    if (_busy || _conflict || _loadFailed || _profile == null) return;
    setState(() => _editing = true);
    final saved = await Navigator.push<PersonalCard>(
      context,
      MaterialPageRoute<PersonalCard>(
        settings: const RouteSettings(name: '/personal-card/visibility'),
        builder: (_) => CardVisibilityPage(
          profile: _profile!,
          original: _card,
          draft: _settings,
          cards: widget.cards,
          profiles: widget.profiles,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      _editing = false;
      if (saved != null) {
        _card = saved;
        _baseline = saved.settings;
        _settings = _settings.copy(visibleFields: saved.settings.visibleFields);
      }
    });
    if (saved != null) await _load(reset: false);
  }

  PersonalCardContent get _content => _card == null
      ? PersonalCardContent.fromProfile(_profile!, _settings)
      : PersonalCardContent.saved(_card!);
  Future<bool> _confirm(String title, String message, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('계속 편집'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> _back() async {
    if (_busy) return;
    if (_dirty &&
        !await _confirm('명함 편집을 마칠까요?', '저장하지 않은 디자인 변경은 사라져요.', '나가기')) {
      return;
    }
    if (!mounted) return;
    setState(() => _allowExit = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.maybePop(context);
    });
  }

  Future<void> _reload() async {
    if (await _confirm('최신 명함을 불러올까요?', '현재 디자인 선택 대신 서버의 명함을 불러와요.', '불러오기') &&
        mounted) {
      await _load();
    }
  }

  Future<void> _save() async {
    if (_busy || _profile == null || _conflict || _loadFailed) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await widget.cards.save(_card, _settings);
      if (!mounted) return;
      setState(() {
        _card = saved;
        _settings = saved.settings;
        _baseline = _settings;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.cards.isLocal
                ? '미리보기에 명함을 저장했어요. 서버에는 전송하지 않았어요.'
                : '명함을 저장했어요.',
          ),
        ),
      );
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _conflict = e is ApiException && e.status == 409;
          _error = _conflict
              ? '명함이 이미 생성됐거나 다른 곳에서 변경됐어요. 선택을 유지했으니 최신 명함을 확인해 주세요.'
              : e is ApiException
              ? e.message
              : '명함을 저장하지 못했어요. 선택을 유지했으니 다시 시도해 주세요.';
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editInfo() async {
    if (_busy || _conflict) return;
    setState(() => _editing = true);
    final saved = await Navigator.push<ProfileData>(
      context,
      MaterialPageRoute<ProfileData>(
        settings: const RouteSettings(name: '/profile/edit'),
        builder: (_) => ManualProfilePage(
          repository: widget.profiles,
          editing: true,
          regionLabel: widget.regionLabel,
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _editing = false);
    if (saved != null) {
      widget.onProfileSaved?.call(saved);
      await _load(reset: false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _allowExit || (!_busy && !_dirty),
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) _back();
    },
    child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: SiniearColors.background,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _profile == null
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(_error ?? '명함을 불러오지 못했어요.'),
                          const SizedBox(height: 16),
                          SiniearButton(label: '다시 불러오기', onPressed: _load),
                        ],
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: _busy ? null : _back,
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 24),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              foregroundColor: SiniearColors.text,
                              textStyle: SiniearTypography.formRegular,
                            ),
                            child: const Text('‹  내 프로필로 돌아가기'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          '나의 두 번째 명함',
                          style: SiniearTypography.formTitle,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'AI가 대화에서 찾은 나를 담았어요\n내용과 디자인을 확인해 저장해요',
                          style: SiniearTypography.formRegular,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          '명함 스타일',
                          style: SiniearTypography.formMedium,
                        ),
                        const SizedBox(height: 16),
                        IgnorePointer(
                          ignoring: _busy,
                          child: SiniearFilterRow(
                            children: [
                              for (final style
                                  in SiniearPersonalCardStyle.values)
                                SizedBox(
                                  width:
                                      style == SiniearPersonalCardStyle.gradient
                                      ? 144
                                      : 96,
                                  child: SiniearChoiceButton(
                                    label: style.label,
                                    selected: _settings.style == style,
                                    textStyle: SiniearTypography.formRegular,
                                    minWidth: 0,
                                    borderRadius: SiniearRadii.field,
                                    onPressed: () => setState(
                                      () => _settings = _settings.copy(
                                        style: style,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        IgnorePointer(
                          ignoring: _busy,
                          child: SiniearCardColorSelector(
                            selected: _settings.color,
                            onChanged: (color) => setState(
                              () => _settings = _settings.copy(color: color),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          '앞면 : 나를 소개하는 한마디',
                          style: SiniearTypography.formRegular,
                        ),
                        const SizedBox(height: 16),
                        SiniearPersonalCardFront(
                          displayName: _content.name,
                          style: _settings.style,
                          cardColor: _settings.color,
                          job: _content.text('job_title'),
                          headline: _content.text('intro'),
                          ageGroup: _content.text('age_band').isEmpty
                              ? null
                              : _content.text('age_band'),
                          showAvatar:
                              _content.fields.containsKey('avatar_key') ||
                              _content.fields.containsKey('photo_url'),
                          avatarImage: _photo == null
                              ? null
                              : MemoryImage(_photo!),
                          avatar:
                              _photo == null &&
                                  _content.text('avatar_key') == 'leaf'
                              ? FittedBox(
                                  child: SvgPicture.asset(
                                    'assets/icons/meeting_leaf.svg',
                                    width: 64,
                                    height: 64,
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          '뒷면 : 직무, 앞으로의 활동과 관심사',
                          style: SiniearTypography.formRegular,
                        ),
                        const SizedBox(height: 16),
                        SiniearPersonalCardBack(
                          style: _settings.style,
                          cardColor: _settings.color,
                          hideEmptyFields: true,
                          job: _content.text('experience'),
                          activityGoals: _content.text('activity_goals'),
                          interests: _content.text(
                            'interests',
                            separator: ' · ',
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: SiniearButton(
                                label: '정보 수정',
                                formTypography: true,
                                variant: SiniearButtonVariant.secondary,
                                onPressed: _busy || _conflict || _loadFailed
                                    ? null
                                    : _editInfo,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: SiniearButton(
                                label: '공개 설정',
                                formTypography: true,
                                variant: SiniearButtonVariant.secondary,
                                onPressed: _busy || _conflict || _loadFailed
                                    ? null
                                    : _visibility,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SiniearButton(
                          label: 'QR로 공유',
                          formTypography: true,
                          variant: SiniearButtonVariant.secondary,
                          borderColor: SiniearColors.primary,
                          onPressed:
                              _busy || _dirty || _card == null || _loadFailed
                              ? null
                              : () => openCardQr(context, cardId: _card!.id),
                        ),
                        if (_photoError != null)
                          TextButton(
                            onPressed: () => _load(reset: false),
                            child: Text(_photoError!),
                          ),
                        if (_error != null) ...[
                          const SizedBox(height: 16),
                          Text(
                            _error!,
                            style: SiniearTypography.formRegular.copyWith(
                              color: SiniearColors.danger,
                            ),
                          ),
                          TextButton(
                            onPressed: _reload,
                            child: Text(
                              _conflict ? '최신 명함 불러오기' : '명함 다시 불러오기',
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                child: SiniearButton(
                  label: '명함 저장하기',
                  formTypography: true,
                  isLoading: _saving,
                  onPressed:
                      _busy || _profile == null || _conflict || _loadFailed
                      ? null
                      : _save,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
