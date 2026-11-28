import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../api/api_client.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import 'interview_repository.dart';
import 'profile_repository.dart';
import 'personal_card_repository.dart';

/// Review is explicit: private draft -> edited preview -> atomic confirmation.
class InterviewReviewPage extends StatefulWidget {
  const InterviewReviewPage({
    super.key,
    required this.controller,
    required this.profiles,
    required this.cards,
  });
  final InterviewController controller;
  final ProfileRepository profiles;
  final PersonalCardRepository cards;
  @override
  State<InterviewReviewPage> createState() => _InterviewReviewPageState();
}

class _InterviewReviewPageState extends State<InterviewReviewPage> {
  static const labels = {
    'experience': '약력',
    'interests': '관심사',
    'activity_goals': '앞으로 하고 싶은 일',
    'strengths': '강점',
    'can_share': '나눌 수 있는 것',
    'want_to_learn': '배우고 싶은 것',
    'intro': '소개 문장',
  };
  static const lists = {
    'interests',
    'activity_goals',
    'strengths',
    'can_share',
    'want_to_learn',
  };
  final _fields = <String, TextEditingController>{};
  ProfileData? _profile;
  PersonalCard? _card, _preview;
  Map<String, dynamic>? _previewBody;
  Uint8List? _photo;
  bool _photoFailed = false;
  bool _loading = true, _working = false, _blocked = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    final draft = widget.controller.view!.draft!;
    for (final key in labels.keys) {
      final value = draft[key];
      _fields[key] = TextEditingController(
        text: value is List ? value.join(', ') : value as String? ?? '',
      );
    }
    _load();
  }

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<Object?>([
        widget.profiles.load(),
        widget.cards.load(),
      ]);
      if (!mounted) return;
      setState(() {
        _profile = results[0] as ProfileData;
        _card = results[1] as PersonalCard?;
        _blocked = false;
        _preview = null;
        _previewBody = null;
      });
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ApiException ? e.message : '프로필을 불러오지 못했어요.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, dynamic> _body() {
    final profile = <String, dynamic>{};
    for (final key in [
      'activity_style',
      'job_title',
      'card_name_mode',
      'age_band',
      'avatar_key',
      'photo_id',
      'nickname',
      'region_code',
    ]) {
      if (_profile!.values.containsKey(key)) {
        profile[key] = _profile!.values[key];
      }
    }
    profile['avatar_key'] ??= 'default';
    profile['card_name_mode'] ??= 'nickname';
    if (widget.controller.view!.draft!['activity_style'] != null) {
      profile['activity_style'] =
          widget.controller.view!.draft!['activity_style'];
    }
    for (final entry in _fields.entries) {
      final text = entry.value.text.trim();
      if (lists.contains(entry.key)) {
        final values = text
            .split(RegExp(r'[,\n]'))
            .map((v) => v.trim())
            .where((v) => v.isNotEmpty)
            .toList();
        if (values.length > 20 || values.any((v) => v.runes.length > 50)) {
          throw ApiException(
            '${labels[entry.key]}는 20개 이하, 각 50자 이내로 입력해 주세요.',
          );
        }
        profile[entry.key] = values;
      } else {
        if (text.runes.length > 500) {
          throw ApiException('${labels[entry.key]}는 500자 이내로 입력해 주세요.');
        }
        profile[entry.key] = text.isEmpty ? null : text;
      }
    }
    return {
      ...(_card?.settings ?? const PersonalCardSettings()).toJson(),
      'version': widget.controller.view!.version,
      'profile_version': _profile!.version,
      'card_version': _card?.version,
      'profile': profile,
    };
  }

  void _edit(String value) {
    setState(() {
      _preview = null;
      _previewBody = null;
    });
  }

  Future<void> _makePreview() async {
    if (_working || _profile == null || _blocked) return;
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final body = _body();
      final data = await widget.controller.repository.preview(
        widget.controller.view!.id,
        body,
      );
      final card = PersonalCard.fromJson({
        ...data,
        'id': 'interview-preview',
        'version': 1,
        'visible_fields': body['visible_fields'],
      });
      Uint8List? photo;
      var photoFailed = false;
      if (PersonalCardContent.saved(card).text('photo_url').isNotEmpty &&
          _profile!.text('photo_id').isNotEmpty) {
        try {
          photo = await widget.profiles.photo(_profile!.text('photo_id'));
        } on Object {
          photoFailed = true;
        }
      }
      if (mounted) {
        setState(() {
          _preview = card;
          _previewBody = body;
          _photo = photo;
          _photoFailed = photoFailed;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _blocked = e is ApiException && e.status == 409;
          _error = e is ApiException ? e.message : '명함을 미리 보지 못했어요.';
        });
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _confirm() async {
    if (_working || _previewBody == null || _blocked) return;
    setState(() {
      _working = true;
      _error = null;
    });
    if (widget.controller.pending != null) {
      await widget.controller.retry();
    } else {
      await widget.controller.confirm(_previewBody!);
    }
    if (!mounted) return;
    setState(() {
      _working = false;
      _error = widget.controller.error;
      _blocked = widget.controller.conflict;
    });
    final saved = widget.controller.savedProfile;
    if (saved != null) Navigator.pop(context, saved);
  }

  Future<void> _reload() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('최신 정보로 다시 확인할까요?'),
        content: const Text('입력한 초안은 유지하고 최신 프로필·명함을 읽어 다시 미리 봐요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('불러오기'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await widget.controller.reload();
    if (mounted && widget.controller.view?.status == 'confirmed') {
      try {
        final profile = await widget.profiles.load();
        if (mounted) Navigator.pop(context, profile);
      } on Object {
        if (mounted) {
          setState(() => _error = '저장된 프로필을 불러오지 못했어요. 프로필 화면에서 확인해 주세요.');
        }
      }
      return;
    }
    if (mounted && widget.controller.view?.status == 'ready') await _load();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_working,
    child: Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: _working
                        ? null
                        : () => Navigator.maybePop(context),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 24),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: SiniearColors.text,
                      textStyle: SiniearTypography.formRegular,
                    ),
                    child: const Text('‹  대화로 돌아가기'),
                  ),
                ),
                const SizedBox(height: 8),
                const Text('정리한 프로필 확인', style: SiniearTypography.formTitle),
                const SizedBox(height: 16),
                const Text(
                  '저장할 내용을 확인하고 수정해 주세요. 기존 명함의 디자인과 공개 설정은 유지돼요.',
                  style: SiniearTypography.formRegular,
                ),
                const SizedBox(height: 24),
                if (_loading)
                  const Center(child: CircularProgressIndicator())
                else ...[
                  for (final entry in labels.entries) ...[
                    SiniearProfileField(
                      label: entry.value,
                      controller: _fields[entry.key],
                      multiline: true,
                      maxLength: lists.contains(entry.key) ? 1040 : 500,
                      enabled: !_working && widget.controller.pending == null,
                      onChanged: _edit,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_preview != null) ...[
                    const Text(
                      '명함에 공개되는 내용',
                      style: SiniearTypography.formMedium,
                    ),
                    const SizedBox(height: 16),
                    SiniearPersonalCardFront(
                      displayName: _preview!.name,
                      style: _preview!.settings.style,
                      cardColor: _preview!.settings.color,
                      job: PersonalCardContent.saved(
                        _preview!,
                      ).text('job_title'),
                      headline: PersonalCardContent.saved(
                        _preview!,
                      ).text('intro'),
                      showAvatar:
                          _preview!.fields.containsKey('avatar_key') ||
                          _preview!.fields.containsKey('photo_url'),
                      avatarImage: _photo == null ? null : MemoryImage(_photo!),
                      avatar:
                          _photo == null &&
                              PersonalCardContent.saved(
                                    _preview!,
                                  ).text('avatar_key') ==
                                  'leaf'
                          ? SvgPicture.asset(
                              'assets/icons/meeting_leaf.svg',
                              width: 48,
                              height: 48,
                            )
                          : null,
                    ),
                    if (_photoFailed)
                      TextButton(
                        onPressed: _working ? null : _makePreview,
                        child: const Text('사진을 불러오지 못했어요. 다시 불러오기'),
                      ),
                    const SizedBox(height: 16),
                    SiniearPersonalCardBack(
                      style: _preview!.settings.style,
                      cardColor: _preview!.settings.color,
                      hideEmptyFields: true,
                      job: PersonalCardContent.saved(
                        _preview!,
                      ).text('job_title'),
                      activityGoals: PersonalCardContent.saved(
                        _preview!,
                      ).text('activity_goals'),
                      interests: PersonalCardContent.saved(
                        _preview!,
                      ).text('interests', separator: ' · '),
                    ),
                    const SizedBox(height: 16),
                  ],
                ],
                if (_error != null) ...[
                  Text(_error!, style: SiniearTypography.formRegular),
                  if (_blocked)
                    TextButton(
                      onPressed: _working ? null : _reload,
                      child: const Text('최신 정보 확인'),
                    )
                  else if (_profile == null)
                    TextButton(onPressed: _load, child: const Text('다시 불러오기')),
                ],
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
          child: SiniearButton(
            label: _working
                ? '처리 중…'
                : _preview == null
                ? '명함 미리보기'
                : '프로필과 명함 저장',
            formTypography: true,
            onPressed: _working || _loading || _profile == null || _blocked
                ? null
                : _preview == null
                ? _makePreview
                : _confirm,
          ),
        ),
      ),
    ),
  );
}
