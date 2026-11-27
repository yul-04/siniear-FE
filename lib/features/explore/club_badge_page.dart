import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../api/api_client.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import '../meetings/meeting_draft.dart' show koreaNow;
import '../profile/group_card_repository.dart';
import 'club_badge_repository.dart';

/// M23/M23-1/M23-2 are draft, preview and persisted states of one editor.
class ClubBadgePage extends StatefulWidget {
  const ClubBadgePage({
    super.key,
    required this.repository,
    this.pickImage,
    this.initialSelection,
    this.now,
  });
  final ClubBadgeRepository repository;
  final Future<BadgeImage?> Function()? pickImage;
  final BadgeImage? initialSelection;
  final DateTime Function()? now;
  @override
  State<ClubBadgePage> createState() => _ClubBadgePageState();
}

class _ClubBadgePageState extends State<ClubBadgePage> {
  BadgeGroup? _group;
  BadgeImage? _saved;
  late BadgeImage? _selection = widget.initialSelection;
  GroupCardData? _card;
  Uint8List? _photo;
  bool _loading = false,
      _busy = false,
      _completed = false,
      _unknown = false,
      _changed = false,
      _allowExit = false;
  String? _error, _imageError, _cardError;
  bool get _canEdit =>
      !_loading && !_busy && !_unknown && (_group?.canManage ?? false);
  BadgeImage? get _display => _selection ?? _saved;
  @override
  void initState() {
    super.initState();
    _load(recover: true);
  }

  Future<void> _load({bool recover = false}) async {
    if (_loading || _busy) return;
    setState(() {
      _loading = true;
      _error = null;
      _imageError = null;
    });
    try {
      final group = await widget.repository.load();
      if (!mounted) return;
      setState(() {
        _group = group;
        _saved = null;
      });
      if (group.canManage) {
        await Future.wait([
          (() async {
            try {
              final image = await widget.repository.image(group);
              if (group.hasBadge && image == null) {
                throw const ApiException('배지 이미지 없음');
              }
              if (mounted) setState(() => _saved = image);
            } on Object {
              if (mounted) setState(() => _imageError = '등록된 배지를 불러오지 못했어요.');
            }
          })(),
          _loadCard(),
        ]);
        if (recover &&
            widget.repository is ApiClubBadgeRepository &&
            widget.pickImage == null &&
            !kIsWeb &&
            defaultTargetPlatform == TargetPlatform.android) {
          try {
            final recovered = await recoverBadgeImage();
            if (mounted && recovered != null) {
              setState(() => _selection = recovered);
            }
          } on Object {
            /* Picking another image remains available. */
          }
        }
      }
      if (mounted) {
        setState(() {
          _completed = group.hasBadge && _selection == null;
          _unknown = false;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ApiException ? e.message : '동호회 정보를 불러오지 못했어요.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadCard() async {
    if (mounted) setState(() => _cardError = null);
    try {
      final card = await widget.repository.card();
      Uint8List? photo;
      if (card != null && card.text('photo_url').isNotEmpty) {
        photo = await widget.repository.cardPhoto(card);
      }
      if (mounted) {
        setState(() {
          _card = card;
          _photo = photo;
        });
      }
    } on Object {
      if (mounted) setState(() => _cardError = '소속 명함을 불러오지 못했어요.');
    }
  }

  Future<void> _pick() async {
    if (!_canEdit) return;
    setState(() => _busy = true);
    try {
      final selected = await (widget.pickImage ?? pickBadgeImage)();
      if (mounted && selected != null) {
        setState(() {
          _selection = selected;
          _completed = false;
          _error = null;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ApiException
              ? e.message
              : '이미지를 선택하지 못했어요. 사진 접근 권한을 확인해 주세요.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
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
              child: const Text('취소'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> _remove() async {
    if (!_canEdit) return;
    if (_selection != null) {
      setState(() {
        _selection = null;
        _completed = _group!.hasBadge;
        _error = null;
      });
      return;
    }
    if (!await _confirm('등록된 배지를 삭제할까요?', '회원들의 소속 명함에 기본 아이콘이 표시돼요.', '삭제') ||
        !mounted) {
      return;
    }
    await _save(remove: true);
  }

  Future<void> _save({bool remove = false}) async {
    if (!_canEdit || (!remove && _selection == null)) return;
    final selection = remove ? null : _selection;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final group = await widget.repository.save(selection);
      if (!mounted) return;
      setState(() {
        _group = group;
        _saved = selection;
        _selection = null;
        _completed = !remove;
        _changed = true;
        _unknown = false;
        _imageError = null;
      });
      if (!remove) {
        try {
          final stored = await widget.repository.image(group);
          if (stored == null) throw const ApiException('배지 이미지 없음');
          if (mounted) {
            setState(
              () => _saved = BadgeImage(
                stored.bytes,
                stored.contentType,
                selection!.filename,
                previewAsset: stored.previewAsset,
                cardAsset: stored.cardAsset,
              ),
            );
          }
        } on Object {
          if (mounted) setState(() => _imageError = '등록된 배지를 불러오지 못했어요.');
        }
      }
      if (!mounted) return;
      if (remove) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('배지를 삭제했어요.')));
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _unknown = e is ApiException && e.uncertain;
          if (_unknown) _changed = true;
          _completed = false;
          _error = _unknown
              ? '등록 결과를 확인하지 못했어요. 현재 배지를 다시 확인해 주세요.'
              : e is ApiException
              ? e.message
              : '배지를 저장하지 못했어요. 다시 시도해 주세요.';
          if (e is ApiException && e.status == 403 && _group != null) {
            _group = BadgeGroup({
              ..._group!.values,
              'my_membership_status': 'none',
            });
          }
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkCurrent() async {
    if (_busy) return;
    if (_selection != null &&
        !await _confirm(
          '현재 배지를 다시 확인할까요?',
          '선택 중인 이미지 대신 서버에 저장된 배지를 불러와요.',
          '불러오기',
        )) {
      return;
    }
    if (!mounted) return;
    setState(() => _selection = null);
    await _load();
  }

  Future<void> _back() async {
    if (_busy || _allowExit) return;
    if (_selection != null &&
        !await _confirm('동호회로 돌아갈까요?', '등록하지 않은 이미지 선택은 사라져요.', '돌아가기')) {
      return;
    }
    if (!mounted) return;
    setState(() => _allowExit = true);
    Navigator.pop(context, _changed);
  }

  Widget _thumbnail() {
    final image = _display;
    if (image == null) {
      return SvgPicture.asset(
        'assets/icons/redesign/club_badge_48.svg',
        width: 48,
        height: 48,
      );
    }
    return Container(
      width: 48,
      height: 48,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: SiniearColors.tint,
        borderRadius: SiniearRadii.field,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: SiniearRadii.field,
        border: Border.all(color: SiniearColors.primary),
      ),
      child: image.previewAsset == null
          ? Image.memory(image.bytes, fit: BoxFit.cover)
          : SvgPicture.asset(image.previewAsset!, width: 48, height: 48),
    );
  }

  @override
  Widget build(BuildContext context) {
    final group = _group, card = _card, image = _display;
    return PopScope(
      canPop: _allowExit || (!_busy && _selection == null && !_changed),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _back();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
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
                        child: const Text('‹  동호회로 돌아가기'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text('배지 이미지 관리', style: SiniearTypography.formTitle),
                    const SizedBox(height: 16),
                    if (group != null) ...[
                      SiniearSurface(
                        color: SiniearColors.tint,
                        bordered: false,
                        minHeight: 96,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              group.name,
                              style: SiniearTypography.formMedium,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              '회장만 등록·변경할 수 있어요',
                              style: SiniearTypography.formRegular,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (_loading)
                      const Center(child: CircularProgressIndicator())
                    else if (group != null && !group.canManage)
                      const Text(
                        '배지 이미지 관리 권한이 없어요. 회장 계정으로 확인해 주세요.',
                        style: SiniearTypography.formRegular,
                      )
                    else if (group != null) ...[
                      SiniearSurface(
                        key: const ValueKey('badge-upload-panel'),
                        minHeight: 200,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(child: _thumbnail()),
                            const SizedBox(height: 8),
                            Text(
                              image?.filename ??
                                  (_imageError != null
                                      ? '배지 이미지를 확인해 주세요'
                                      : '아직 등록된 배지가 없어요'),
                              textAlign: TextAlign.center,
                              style: SiniearTypography.formRegular,
                            ),
                            const SizedBox(height: 8),
                            Center(
                              child: SizedBox(
                                width: 168,
                                child: OutlinedButton(
                                  onPressed: _canEdit ? _pick : null,
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(168, 48),
                                    padding: const EdgeInsets.all(8),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    textStyle: SiniearTypography.formRegular,
                                    shape: const RoundedRectangleBorder(
                                      borderRadius: SiniearRadii.field,
                                    ),
                                  ),
                                  child: Text(
                                    image == null ? '이미지 선택' : '이미지 변경',
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (image == null)
                              Text(
                                '미등록 시 기본 아이콘을 사용해요',
                                style: SiniearTypography.formRegular.copyWith(
                                  color: SiniearColors.navInactive,
                                ),
                              )
                            else
                              TextButton(
                                onPressed: _canEdit ? _remove : null,
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(0, 24),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  foregroundColor: SiniearColors.navInactive,
                                  textStyle: SiniearTypography.formRegular,
                                ),
                                child: const Text('이미지 삭제'),
                              ),
                          ],
                        ),
                      ),
                      if (_imageError != null)
                        TextButton(
                          onPressed: _load,
                          child: Text('$_imageError 다시 불러오기'),
                        ),
                      const SizedBox(height: 16),
                      Text(
                        _completed
                            ? '배지가 등록되었어요\n회원들의 소속 명함에 적용돼요'
                            : 'PNG·JPG 이미지, 정사각형을 권장해요\n회원들의 소속 명함에 표시돼요',
                        style: SiniearTypography.formRegular,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        '소속 명함 미리보기',
                        style: SiniearTypography.formMedium,
                      ),
                      const SizedBox(height: 8),
                      if (_cardError != null) ...[
                        Text(_cardError!, style: SiniearTypography.formRegular),
                        TextButton(
                          onPressed: _loadCard,
                          child: const Text('명함 다시 불러오기'),
                        ),
                      ] else if (card == null)
                        const Text(
                          '미리 볼 소속 명함이 없어요.',
                          style: SiniearTypography.formRegular,
                        )
                      else
                        SiniearGroupCard(
                          group: group.name,
                          displayName: card.name,
                          membership: card.membershipLabel(
                            (widget.now ?? koreaNow)(),
                          ),
                          ageGroup: card.text('age_band').isEmpty
                              ? null
                              : card.text('age_band'),
                          activityTitle: card.text('title'),
                          defaultBadge: SvgPicture.asset(
                            'assets/cards/group-badge-default-m23.svg',
                            width: 56,
                            height: 56,
                          ),
                          badgeImage: image == null || image.cardAsset != null
                              ? null
                              : MemoryImage(image.bytes),
                          badge: image?.cardAsset == null
                              ? null
                              : SvgPicture.asset(
                                  image!.cardAsset!,
                                  width: 56,
                                  height: 56,
                                ),
                          showAvatar:
                              card.has('avatar_key') || card.has('photo_url'),
                          avatarImage: _photo == null
                              ? null
                              : MemoryImage(_photo!),
                          avatar:
                              _photo == null &&
                                  card.text('avatar_key') == 'leaf'
                              ? SvgPicture.asset(
                                  'assets/icons/meeting_leaf.svg',
                                  width: 48,
                                  height: 48,
                                )
                              : null,
                        ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Text(_error!, style: SiniearTypography.formRegular),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : _unknown
                            ? _checkCurrent
                            : _load,
                        child: Text(_unknown ? '현재 배지 확인' : '다시 불러오기'),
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
                    label: _busy
                        ? '처리 중…'
                        : _completed
                        ? '동호회로 돌아가기'
                        : '배지 등록하기',
                    formTypography: true,
                    onPressed: _busy || _loading || _unknown
                        ? null
                        : _completed
                        ? _back
                        : _canEdit && _selection != null
                        ? _save
                        : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
