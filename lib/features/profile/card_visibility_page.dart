import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../api/api_client.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import 'personal_card_repository.dart';
import 'profile_repository.dart';

const _options = <(String, List<String>)>[
  ('한 줄 소개', ['intro']),
  ('직무', ['job_title']),
  ('앞으로 하고 싶은 일', ['activity_goals']),
  ('관심사', ['interests']),
  ('기존 약력', ['experience']),
  ('연령대 (선택)', ['age_band']),
  ('프로필 사진·캐릭터', ['avatar_key', 'photo_url']),
];

/// N05 edits visibility independently of any unsaved N03 design choices.
class CardVisibilityPage extends StatefulWidget {
  const CardVisibilityPage({
    super.key,
    required this.profile,
    required this.original,
    required this.draft,
    required this.cards,
    required this.profiles,
  });
  final ProfileData profile;
  final PersonalCard? original;
  final PersonalCardSettings draft;
  final PersonalCardRepository cards;
  final ProfileRepository profiles;
  @override
  State<CardVisibilityPage> createState() => _CardVisibilityPageState();
}

class _CardVisibilityPageState extends State<CardVisibilityPage> {
  late ProfileData _profile = widget.profile;
  late PersonalCard? _original = widget.original;
  late List<String> _baseline = List.of(widget.draft.visibleFields);
  late Set<String> _selected = _baseline.toSet();
  bool _saving = false,
      _reloading = false,
      _allowExit = false,
      _conflict = false;
  String? _error;
  bool get _busy => _saving || _reloading;
  bool get _dirty =>
      _selected.length != _baseline.toSet().length ||
      !_selected.containsAll(_baseline);
  // Keep fields outside N05 (strengths, can_share, region_code, etc.) unchanged.
  List<String> get _fields => [
    ..._baseline.where(_selected.contains),
    ..._selected.where((key) => !_baseline.contains(key)),
  ];

  Future<bool> _confirm(String title, String message, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('계속 설정'),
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
        !await _confirm('공개 설정을 마칠까요?', '저장하지 않은 공개 설정은 사라져요.', '나가기')) {
      return;
    }
    if (!mounted) return;
    setState(() => _allowExit = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.maybePop(context);
    });
  }

  Future<void> _save() async {
    if (_busy || _conflict) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      // Existing cards retain their persisted design, even if N03 has a draft.
      final settings = (_original?.settings ?? widget.draft).copy(
        visibleFields: _fields,
      );
      final saved = await widget.cards.save(_original, settings);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.cards.isLocal
                ? '미리보기에 공개 설정을 저장했어요. 서버에는 전송하지 않았어요.'
                : '공개 설정을 저장했어요.',
          ),
        ),
      );
      setState(() {
        _saving = false;
        _allowExit = true;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context, saved);
      });
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _conflict = e is ApiException && e.status == 409;
          _error = _conflict
              ? '명함이 이미 생성됐거나 다른 곳에서 변경됐어요. 선택을 유지했으니 최신 명함을 확인해 주세요.'
              : e is ApiException
              ? e.message
              : '공개 설정을 저장하지 못했어요. 선택을 유지했으니 다시 시도해 주세요.';
        });
      }
    }
  }

  Future<void> _reload() async {
    if (_busy ||
        !await _confirm('최신 명함을 불러올까요?', '현재 선택 대신 서버의 공개 설정을 표시해요.', '불러오기')) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _reloading = true;
      _error = null;
    });
    try {
      final result = await Future.wait<Object?>([
        widget.profiles.load(),
        widget.cards.load(),
      ]);
      if (!mounted) return;
      setState(() {
        _profile = result[0] as ProfileData;
        _original = result[1] as PersonalCard?;
        _baseline = List.of(
          _original?.settings.visibleFields ?? widget.draft.visibleFields,
        );
        _selected = _baseline.toSet();
        _conflict = false;
      });
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ApiException ? e.message : '최신 공개 설정을 불러오지 못했어요.',
        );
      }
    } finally {
      if (mounted) setState(() => _reloading = false);
    }
  }

  String _description(String key, bool visible) {
    if (!visible) return '나만 보기';
    if (key == 'intro') return '나를 소개하는 한마디';
    if (key == 'avatar_key') {
      if (_profile.text('photo_id').isNotEmpty) return '프로필 사진 사용';
      return _profile.text('avatar_key') == 'leaf' ? '새싹 캐릭터 사용' : '기본 캐릭터 사용';
    }
    final raw = _profile.values[key];
    final value = raw is List
        ? raw.whereType<String>().join(' · ')
        : raw is String
        ? raw
        : '';
    return value.isEmpty ? '입력한 내용이 없어요' : value;
  }

  Widget _option(String label, List<String> keys) {
    final visible = keys.any(_selected.contains);
    return SiniearSurface(
      key: ValueKey('visibility-${keys.first}'),
      minHeight: 88,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: SiniearProfileInfo(
              label: label,
              value: _description(keys.first, visible),
            ),
          ),
          const SizedBox(width: 16),
          Semantics(
            label: '$label 공개 여부',
            child: IgnorePointer(
              ignoring: _busy,
              child: SiniearVisibilityToggle(
                isPublic: visible,
                onChanged: (value) => setState(() {
                  if (value) {
                    _selected.addAll(keys);
                  } else {
                    _selected.removeAll(keys);
                  }
                }),
              ),
            ),
          ),
        ],
      ),
    );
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
              child: ListView(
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
                      child: const Text('‹  개인 명함으로 돌아가기'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text('명함 공개 정보', style: SiniearTypography.formTitle),
                  const SizedBox(height: 24),
                  for (var i = 0; i < _options.length; i++) ...[
                    if (i != 0) const SizedBox(height: 16),
                    _option(_options[i].$1, _options[i].$2),
                  ],
                  const SizedBox(height: 24),
                  const SiniearSurface(
                    color: SiniearColors.tint,
                    bordered: false,
                    minHeight: 88,
                    child: Text(
                      '명함에는 선택한 이름과 공개 정보만 표시돼요\n실명은 기본 비공개예요',
                      style: SiniearTypography.formRegular,
                    ),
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
                        onPressed: _busy ? null : _reload,
                        child: const Text('최신 명함 불러오기'),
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
                  label: '공개 설정 저장',
                  formTypography: true,
                  isLoading: _saving,
                  onPressed: _busy || _conflict ? null : _save,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
