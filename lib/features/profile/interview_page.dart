import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import 'interview_repository.dart';
import 'manual_profile_page.dart';
import 'interview_profile_repository.dart';
import 'profile_repository.dart';
import 'personal_card_repository.dart';
import 'group_recommendations.dart';

/// N09-A and N09 are empty/result states of one conversation.
class InterviewPage extends StatefulWidget {
  const InterviewPage({
    super.key,
    required this.controller,
    required this.profiles,
    required this.cards,
    this.firstVisit = false,
    this.recommendations,
    this.onProfileSaved,
  });
  final InterviewController controller;
  final ProfileRepository profiles;
  final PersonalCardRepository cards;
  final bool firstVisit;
  final GroupRecommendationsRepository? recommendations;
  final ValueChanged<ProfileData>? onProfileSaved;
  @override
  State<InterviewPage> createState() => _InterviewPageState();
}

class _InterviewPageState extends State<InterviewPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _openingReview = false, _leaving = false;
  ProfileData? _savedData;
  InterviewController get _chat => widget.controller;
  @override
  void initState() {
    super.initState();
    _chat.addListener(_changed);
    _open();
  }

  Future<void> _open() async {
    await _chat.open();
    if (!mounted) return;
    if (_chat.savedProfile != null) {
      _saved(_chat.savedProfile!);
    } else if (_chat.view?.status == 'confirmed') {
      try {
        final data = await widget.profiles.load();
        if (mounted) _saved(data);
      } on Object {
        /* Returning to the profile remains available. */
      }
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _chat.removeListener(_changed);
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _saved(ProfileData data) {
    if (widget.recommendations != null) {
      final changed =
          _savedData?.version != data.version || _savedData?.id != data.id;
      setState(() => _savedData = data);
      if (changed) widget.onProfileSaved?.call(data);
      return;
    }
    if (!_leaving) {
      _leaving = true;
      Navigator.pop(context, data);
    }
  }

  Future<void> _leave() async {
    if (_chat.busy || _openingReview || _leaving) return;
    if (_input.text.trim().isNotEmpty) {
      final exit = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('이야기를 나중에 이어갈까요?'),
          content: const Text('보낸 대화는 이어갈 수 있지만 아직 보내지 않은 입력은 사라져요.'),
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
    setState(() => _leaving = true);
    Navigator.pop(context, _savedData);
  }

  Future<void> _send() async {
    if (!_chat.canAnswer) return;
    final text = _input.text;
    await _chat.answer(text);
    if (!mounted) return;
    if (_chat.error == null && _input.text == text) _input.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _retry() async {
    await _chat.retry();
    if (!mounted) return;
    if (_chat.savedProfile != null) {
      _saved(_chat.savedProfile!);
    } else if (_chat.error == null) {
      _input.clear();
    }
  }

  Future<void> _reload() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('최신 대화를 확인할까요?'),
        content: const Text('서버에 저장된 현재 질문을 확인해요. 입력한 이야기는 유지해요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('계속 보기'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('확인'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await _chat.reload();
      if (mounted && _chat.view?.status == 'confirmed') {
        try {
          final profile = await widget.profiles.load();
          if (mounted) _saved(profile);
        } on Object {
          /* The profile screen can still be opened from the back link. */
        }
      }
    }
  }

  Future<void> _review() async {
    if (!_chat.canReview || _openingReview) return;
    setState(() => _openingReview = true);
    final saved = await Navigator.push<ProfileData>(
      context,
      MaterialPageRoute<ProfileData>(
        settings: const RouteSettings(name: '/profile/edit'),
        builder: (_) => ManualProfilePage(
          editing: true,
          backLabel: '‹  대화로 돌아가기',
          repository: InterviewProfileRepository(
            controller: _chat,
            profiles: widget.profiles,
            cards: widget.cards,
          ),
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _openingReview = false);
    if (saved != null) _saved(saved);
  }

  Widget _summary(Map<String, dynamic> draft) => Column(
    key: const ValueKey('interview-draft'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 16),
      const SizedBox(
        height: 24,
        child: Center(
          child: Divider(height: 1, thickness: 1, color: SiniearColors.border),
        ),
      ),
      const SizedBox(height: 16),
      const Text('프로필 정리 결과', style: SiniearTypography.formMedium),
      const SizedBox(height: 8),
      Text(
        _savedData != null ? '저장한 프로필이에요' : '대화에서 정리한 초안이에요',
        style: SiniearTypography.formRegular.copyWith(
          color: SiniearColors.navInactive,
        ),
      ),
      const SizedBox(height: 8),
      for (final entry in const {
        'experience': '약력',
        'interests': '관심사',
        'activity_goals': '앞으로 하고 싶은 일',
        'strengths': '강점',
        'can_share': '나눌 수 있는 것',
        'want_to_learn': '배우고 싶은 것',
        'intro': '소개',
      }.entries)
        if (draft[entry.key] is String &&
                (draft[entry.key] as String).isNotEmpty ||
            draft[entry.key] is List && (draft[entry.key] as List).isNotEmpty)
          Text(
            '${entry.value} : ${draft[entry.key] is List ? (draft[entry.key] as List).join(', ') : draft[entry.key]}',
            style: SiniearTypography.formRegular,
          ),
    ],
  );
  @override
  Widget build(BuildContext context) {
    final ready = _chat.view?.status == 'ready', draft = _chat.view?.draft;
    return PopScope(
      canPop:
          _leaving ||
          (!_chat.busy && !_openingReview && _input.text.trim().isEmpty),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _leave();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          body: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: _chat.busy ? null : _leave,
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 24),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                foregroundColor: SiniearColors.text,
                                textStyle: SiniearTypography.formRegular,
                              ),
                              child: Text(
                                widget.firstVisit
                                    ? '‹  홈으로 돌아가기'
                                    : '‹  프로필로 돌아가기',
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            '나의 이야기 나누기',
                            style: SiniearTypography.formTitle,
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            '편하게 이야기하면 프로필로 정리해드려요\n정리된 내용은 직접 확인하고 수정할 수 있어요',
                            style: SiniearTypography.formRegular,
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            height: 32,
                            child: Row(
                              children: [
                                const Expanded(
                                  child: Divider(
                                    color: SiniearColors.border,
                                    thickness: 1,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                SizedBox(
                                  width: 80,
                                  child: Text(
                                    '대화 내용',
                                    textAlign: TextAlign.center,
                                    style: SiniearTypography.formRegular
                                        .copyWith(
                                          color: SiniearColors.navInactive,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                const Expanded(
                                  child: Divider(
                                    color: SiniearColors.border,
                                    thickness: 1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          for (var i = 0; i < _chat.messages.length; i++) ...[
                            if (i != 0) const SizedBox(height: 24),
                            SiniearProfileChatBubble(
                              message: _chat.messages[i]['text'] as String,
                              isUser: _chat.messages[i]['user'] == true,
                            ),
                          ],
                          if (_savedData != null)
                            _summary(_savedData!.values)
                          else if (draft != null)
                            _summary(draft),
                          if (_savedData != null &&
                              widget.recommendations != null)
                            GroupRecommendationsSection(
                              key: ValueKey(
                                'recommendations-${_savedData!.id}-${_savedData!.version}',
                              ),
                              repository: widget.recommendations!,
                            ),
                          if (_chat.busy)
                            const Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(child: CircularProgressIndicator()),
                            ),
                          if (_chat.error != null) ...[
                            const SizedBox(height: 16),
                            Text(
                              _chat.error!,
                              style: SiniearTypography.formRegular,
                            ),
                            TextButton(
                              onPressed: _chat.busy
                                  ? null
                                  : _chat.conflict
                                  ? _reload
                                  : _retry,
                              child: Text(
                                _chat.conflict ? '최신 상태 확인' : '다시 시도',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (_savedData == null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _input,
                                enabled: _chat.canAnswer,
                                minLines: 1,
                                maxLines: 4,
                                maxLength: 2000,
                                style: SiniearTypography.formRegular,
                                textInputAction: TextInputAction.send,
                                onChanged: (_) => setState(() {}),
                                onSubmitted: (_) => _send(),
                                decoration: InputDecoration(
                                  counterText: '',
                                  hintText: '이야기를 더 남겨주세요',
                                  hintStyle: SiniearTypography.formRegular
                                      .copyWith(
                                        color: SiniearColors.navInactive,
                                      ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 96,
                              child: OutlinedButton(
                                onPressed: _chat.canAnswer ? _send : null,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(96, 56),
                                  padding: const EdgeInsets.all(8),
                                  backgroundColor: SiniearColors.tint,
                                  disabledBackgroundColor: SiniearColors.tint,
                                  disabledForegroundColor: SiniearColors.text,
                                  foregroundColor: SiniearColors.text,
                                  textStyle: SiniearTypography.formRegular,
                                  side: const BorderSide(
                                    color: SiniearColors.primary,
                                  ),
                                  shape: const RoundedRectangleBorder(
                                    borderRadius: SiniearRadii.field,
                                  ),
                                ),
                                child: const Text('보내기'),
                              ),
                            ),
                          ],
                        ),
                      ),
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
                    label: _savedData != null
                        ? '내 프로필로 돌아가기'
                        : ready
                        ? '정리한 프로필 확인'
                        : '나중에 계속하기',
                    formTypography: true,
                    variant: ready
                        ? SiniearButtonVariant.primary
                        : SiniearButtonVariant.secondary,
                    onPressed: _savedData != null
                        ? _leave
                        : ready
                        ? (_chat.canReview && !_openingReview ? _review : null)
                        : (_chat.busy ? null : _leave),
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
