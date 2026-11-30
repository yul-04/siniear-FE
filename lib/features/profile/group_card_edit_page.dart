import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../api/api_client.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import '../meetings/meeting_draft.dart' show koreaNow;
import 'group_card_repository.dart';

/// N10/N12 share the same editor. Badge ownership stays with the group.
class GroupCardEditPage extends StatefulWidget {
  const GroupCardEditPage({
    super.key,
    required this.repository,
    required this.card,
    this.now,
    this.badge,
    this.photo,
  });
  final GroupCardRepository repository;
  final GroupCardData card;
  final DateTime Function()? now;
  final Uint8List? badge, photo;
  @override
  State<GroupCardEditPage> createState() => _GroupCardEditPageState();
}

class _GroupCardEditPageState extends State<GroupCardEditPage> {
  late GroupCardData _card = widget.card;
  late final _role = TextEditingController(
    text: _card.values['role'] as String? ?? '',
  );
  late final _intro = TextEditingController(
    text: _card.values['group_intro'] as String? ?? '',
  );
  late String? _title = _card.selectedTitleId;
  List<GroupCardTitle> _titles = [];
  late Uint8List? _badge = widget.badge, _photo = widget.photo;
  String? _mediaError;
  bool _loading = true,
      _saving = false,
      _conflict = false,
      _allowExit = false,
      _titlesFailed = false;
  String? _error;
  String? _optional(String text) => text.trim().isEmpty ? null : text.trim();
  Map<String, dynamic> get _changes {
    final visible = (_card.values['visible_fields'] as List).cast<String>();
    final displayed = <String>{
      ...visible,
      if (_optional(_role.text) != null) 'role',
      if (_optional(_intro.text) != null) 'group_intro',
      if (_title != null && _titles.any((title) => title.id == _title)) 'title',
    };
    return {
      if (_optional(_role.text) != _card.values['role'])
        'role': _optional(_role.text),
      if (_optional(_intro.text) != _card.values['group_intro'])
        'group_intro': _optional(_intro.text),
      if (_title != _card.selectedTitleId) 'selected_title_id': _title,
      if (displayed.length != visible.length)
        'visible_fields': displayed.toList(),
    };
  }

  @override
  void initState() {
    super.initState();
    _role.addListener(_changed);
    _intro.addListener(_changed);
    _loadTitles();
    _loadMedia();
  }

  Future<void> _loadMedia() async {
    if (mounted) setState(() => _mediaError = null);
    await Future.wait([
      (() async {
        if (!_card.hasBadge || _card.badgeAsset != null || _badge != null) {
          return;
        }
        try {
          final bytes = await widget.repository.badge(_card);
          if (bytes == null) throw const ApiException('동호회 배지를 불러오지 못했어요.');
          if (mounted) setState(() => _badge = bytes);
        } on Object {
          if (mounted) setState(() => _mediaError = '명함 이미지를 불러오지 못했어요.');
        }
      })(),
      (() async {
        if (_card.text('photo_url').isEmpty || _photo != null) return;
        try {
          final bytes = await widget.repository.photo(_card);
          if (bytes == null) throw const ApiException('프로필 사진을 불러오지 못했어요.');
          if (mounted) setState(() => _photo = bytes);
        } on Object {
          if (mounted) setState(() => _mediaError = '명함 이미지를 불러오지 못했어요.');
        }
      })(),
    ]);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _role.dispose();
    _intro.dispose();
    super.dispose();
  }

  Future<void> _loadTitles() async {
    setState(() {
      _loading = true;
      _titlesFailed = false;
      _error = null;
    });
    try {
      final titles = await widget.repository.titles(_card);
      if (mounted) setState(() => _titles = titles);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _titlesFailed = true;
          _error = e is ApiException ? e.message : '활동 칭호를 불러오지 못했어요.';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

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
    if (_saving) return;
    if (_changes.isNotEmpty &&
        !await _confirm('명함 편집을 마칠까요?', '저장하지 않은 변경은 사라져요.', '나가기')) {
      return;
    }
    if (!mounted) return;
    setState(() => _allowExit = true);
    Navigator.pop(context);
  }

  Future<void> _reload() async {
    if (!await _confirm(
          '최신 명함을 불러올까요?',
          '현재 입력한 내용 대신 서버에 저장된 내용을 표시해요.',
          '불러오기',
        ) ||
        !mounted) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final rows = await widget.repository.load();
      final found = rows.where(
        (c) => c.id == _card.id && c.membershipId == _card.membershipId,
      );
      if (found.isEmpty) {
        throw const ApiException('현재 소속 명함을 찾을 수 없어요. 모임 명함으로 돌아가 주세요.');
      }
      if (!mounted) return;
      setState(() {
        _card = found.first;
        _role.text = _card.values['role'] as String? ?? '';
        _intro.text = _card.values['group_intro'] as String? ?? '';
        _title = _card.selectedTitleId;
        _conflict = false;
      });
      await _loadTitles();
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ApiException ? e.message : '명함을 불러오지 못했어요.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _save() async {
    if (_saving || _conflict) return;
    if (_title != _card.selectedTitleId &&
        !_titles.any((t) => t.id == _title)) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await widget.repository.save(_card, _changes);
      if (!mounted) return;
      setState(() => _allowExit = true);
      Navigator.pop(context, saved);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _conflict = e is ApiException && e.status == 409;
          _error = _conflict
              ? '다른 곳에서 명함이 변경됐어요. 입력한 내용을 유지했으니 최신 명함을 확인해 주세요.'
              : e is ApiException
              ? e.message
              : '명함을 저장하지 못했어요. 다시 시도해 주세요.';
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = _titles.where((t) => t.id == _title);
    final title = selected.isNotEmpty ? selected.first : _card.title;
    return PopScope(
      canPop: _allowExit || (!_saving && _changes.isEmpty),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _back();
      },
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
                      onPressed: _saving ? null : _back,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 24),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        foregroundColor: SiniearColors.text,
                        textStyle: SiniearTypography.formRegular,
                      ),
                      child: const Text('‹  모임 명함으로 돌아가기'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text('모임 명함 꾸미기', style: SiniearTypography.formTitle),
                  const SizedBox(height: 16),
                  SiniearSurface(
                    color: SiniearColors.tint,
                    bordered: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          '모임 가입 연차',
                          style: SiniearTypography.formRegular,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _card.membershipLabel((widget.now ?? koreaNow)()),
                          style: SiniearTypography.formRegular,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SiniearGroupCard(
                    group: _card.groupName,
                    displayName: _card.name,
                    membership: _card.membershipLabel(
                      (widget.now ?? koreaNow)(),
                    ),
                    activityTitle: title.label,
                    activityTier: title.tier?.name,
                    badgeImage: _badge == null ? null : MemoryImage(_badge!),
                    badge: _card.badgeAsset == null
                        ? null
                        : SvgPicture.asset(
                            _card.badgeAsset!,
                            width: 56,
                            height: 56,
                          ),
                    showAvatar:
                        _card.has('avatar_key') || _card.has('photo_url'),
                    avatarImage: _photo == null ? null : MemoryImage(_photo!),
                    avatar: _photo == null && _card.text('avatar_key') == 'leaf'
                        ? SvgPicture.asset(
                            'assets/icons/meeting_leaf.svg',
                            width: 48,
                            height: 48,
                          )
                        : null,
                  ),
                  if (_mediaError != null)
                    TextButton(
                      onPressed: _loadMedia,
                      child: Text('$_mediaError 다시 불러오기'),
                    ),
                  const SizedBox(height: 16),
                  const Text('대표 칭호', style: SiniearTypography.formMedium),
                  const SizedBox(height: 8),
                  Text(
                    '1개 선택',
                    style: SiniearTypography.formRegular.copyWith(
                      color: SiniearColors.navInactive,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    '활동으로 받은 칭호 중 하나만 표시해요\n기록으로 확인된 칭호만 선택할 수 있어요',
                    style: SiniearTypography.formRegular,
                  ),
                  const SizedBox(height: 16),
                  if (_loading)
                    const Center(child: CircularProgressIndicator())
                  else if (_titles.isEmpty && _error == null)
                    const Text(
                      '아직 받은 활동 칭호가 없어요.',
                      style: SiniearTypography.formRegular,
                    ),
                  IgnorePointer(
                    ignoring: _saving,
                    child: Column(
                      children: [
                        for (var i = 0; i < _titles.length; i++) ...[
                          if (i != 0) const SizedBox(height: 8),
                          SiniearActivityTitleOption(
                            label: _titles[i].label,
                            tier: _titles[i].tier?.name,
                            selected: _title == _titles[i].id,
                            onPressed: () =>
                                setState(() => _title = _titles[i].id),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SiniearProfileField(
                    label: '하는 일',
                    controller: _role,
                    maxLength: 100,
                    enabled: !_saving,
                  ),
                  const SizedBox(height: 16),
                  SiniearProfileField(
                    label: '소개 문장',
                    controller: _intro,
                    multiline: true,
                    maxLength: 500,
                    enabled: !_saving,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '작성한 내용만 명함에 표시돼요',
                    style: SiniearTypography.formRegular.copyWith(
                      color: SiniearColors.navInactive,
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(_error!, style: SiniearTypography.formRegular),
                    if (_conflict || _titlesFailed)
                      TextButton(
                        onPressed: _saving
                            ? null
                            : _conflict
                            ? _reload
                            : _loadTitles,
                        child: Text(_conflict ? '최신 명함 확인' : '칭호 다시 불러오기'),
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                child: SiniearButton(
                  label: _saving ? '저장 중…' : '모임 명함 저장',
                  formTypography: true,
                  onPressed: _saving || _conflict ? null : _save,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
