import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../api/api_client.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import 'profile_photo_picker.dart';
import 'profile_repository.dart';

/// N11 returns a draft. The enclosing profile form performs the versioned save.
class ProfileAppearance {
  const ProfileAppearance({
    this.avatar = 'default',
    this.photoId,
    this.bytes,
    this.photo,
  });
  final String avatar;
  final String? photoId;
  final Uint8List? bytes;
  final ProfilePhoto? photo;
  bool get usesPhoto => photoId != null || photo != null;
}

class ProfileAppearancePage extends StatefulWidget {
  const ProfileAppearancePage({
    super.key,
    required this.initial,
    this.pickPhoto,
  });
  final ProfileAppearance initial;
  final Future<ProfilePhoto?> Function()? pickPhoto;
  @override
  State<ProfileAppearancePage> createState() => _ProfileAppearancePageState();
}

class _ProfileAppearancePageState extends State<ProfileAppearancePage> {
  late ProfileAppearance _selected = widget.initial;
  bool _picking = false, _allowExit = false;
  String? _error;
  bool get _dirty =>
      _selected.avatar != widget.initial.avatar ||
      _selected.photoId != widget.initial.photoId ||
      !identical(_selected.photo, widget.initial.photo);
  Future<void> _back() async {
    if (_picking) return;
    if (_dirty) {
      final exit = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('모습 선택을 마칠까요?'),
          content: const Text('선택한 모습은 적용되지 않아요.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('계속 선택'),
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
    if (!mounted) return;
    setState(() => _allowExit = true);
    Navigator.pop(context);
  }

  Future<void> _pick() async {
    if (_picking) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final photo = await (widget.pickPhoto ?? pickProfilePhoto)();
      if (photo != null && mounted) {
        setState(
          () => _selected = ProfileAppearance(
            avatar: _selected.avatar,
            photo: photo,
            bytes: photo.bytes,
          ),
        );
      }
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ApiException
              ? e.message
              : '사진을 선택하지 못했어요. 사진 접근 권한을 확인해 주세요.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _allowExit || (!_picking && !_dirty),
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
                    onPressed: _picking ? null : _back,
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 24),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: SiniearColors.text,
                      textStyle: SiniearTypography.formRegular,
                    ),
                    child: const Text('‹  프로필 수정으로 돌아가기'),
                  ),
                ),
                const SizedBox(height: 8),
                const Text('사진·캐릭터 선택', style: SiniearTypography.formTitle),
                const SizedBox(height: 24),
                const Text(
                  '캐릭터와 사진 중 하나를 사용할 수 있어요\n개인 명함과 모임 명함에 동일하게 반영돼요',
                  style: SiniearTypography.formRegular,
                ),
                const SizedBox(height: 24),
                Material(
                  color: !_selected.usesPhoto && _selected.avatar == 'default'
                      ? SiniearColors.tint
                      : SiniearColors.background,
                  shape: RoundedRectangleBorder(
                    borderRadius: SiniearRadii.control,
                    side: BorderSide(
                      color:
                          !_selected.usesPhoto && _selected.avatar == 'default'
                          ? SiniearColors.primary
                          : SiniearColors.border,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _picking
                        ? null
                        : () => setState(
                            () => _selected = const ProfileAppearance(),
                          ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 96),
                        child: Row(
                          children: [
                            const SiniearProfileAvatar(),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    '기본 캐릭터',
                                    style: SiniearTypography.formMedium,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    !_selected.usesPhoto &&
                                            _selected.avatar == 'default'
                                        ? '선택됨'
                                        : '선택하기',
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
                ),
                const SizedBox(height: 24),
                SiniearSurface(
                  minHeight: 176,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        '내 사진 올리기',
                        style: SiniearTypography.formMedium,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '사진을 선택하면 캐릭터 대신 표시돼요',
                        style: SiniearTypography.formRegular,
                      ),
                      const SizedBox(height: 8),
                      if (_selected.usesPhoto) ...[
                        Center(
                          child: SiniearProfileAvatar(
                            image: _selected.bytes == null
                                ? null
                                : MemoryImage(_selected.bytes!),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          '사진 선택됨',
                          style: SiniearTypography.formRegular,
                        ),
                        const SizedBox(height: 8),
                      ],
                      SiniearButton(
                        label: _picking ? '사진을 불러오는 중…' : '사진 선택',
                        formTypography: true,
                        variant: SiniearButtonVariant.secondary,
                        onPressed: _picking ? null : _pick,
                      ),
                    ],
                  ),
                ),
                if (!_selected.usesPhoto && _selected.avatar == 'leaf') ...[
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      SvgPicture.asset(
                        'assets/icons/meeting_leaf.svg',
                        width: 64,
                        height: 64,
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Text(
                          '현재 새싹 캐릭터 사용 중',
                          style: SiniearTypography.formRegular,
                        ),
                      ),
                    ],
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(_error!, style: SiniearTypography.formRegular),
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
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: SiniearButton(
                label: '이 모습 사용하기',
                formTypography: true,
                onPressed: _picking
                    ? null
                    : () {
                        setState(() => _allowExit = true);
                        Navigator.pop(context, _selected);
                      },
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
