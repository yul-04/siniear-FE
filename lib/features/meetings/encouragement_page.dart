import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import 'encouragement_repository.dart';
import 'meeting_data.dart';
import 'meeting_draft.dart' show koreaNow;

class EncouragementPage extends StatefulWidget {
  const EncouragementPage({
    super.key,
    required this.meeting,
    required this.repository,
    required this.store,
    this.now,
  });
  final MeetingDetail meeting;
  final EncouragementRepository repository;
  final EncouragementStore store;
  final DateTime Function()? now;
  @override
  State<EncouragementPage> createState() => _EncouragementPageState();
}

class _EncouragementPageState extends State<EncouragementPage> {
  late final _journal = EncouragementJournal(
    widget.repository,
    widget.store,
    widget.meeting.id,
  );
  final _text = TextEditingController();
  final _tags = <String>{};
  final _drafts = <String, (List<String>, String)>{};
  final _scroll = ScrollController();
  List<EncouragementRecipient> _recipients = [];
  EncouragementRecipient? _selected;
  bool _loading = true, _busy = false, _ready = false, _closed = false;
  String? _error, _notice;
  String? get _windowMessage {
    final meeting = widget.meeting;
    if (meeting.clubId == null) return '응원 후기는 동호회 일정에서 보낼 수 있어요.';
    if (meeting.status == 'canceled') return '취소된 일정에는 응원을 보낼 수 없어요.';
    final end = meeting.endAt;
    if (end == null) return '일정 종료 시간을 확인하지 못했어요.';
    final now = (widget.now ?? koreaNow)();
    if (now.isBefore(end)) return '일정이 끝난 뒤 응원을 보낼 수 있어요.';
    if (_closed || now.isAfter(end.add(const Duration(hours: 72)))) {
      return '응원 작성 기간이 끝났어요. 일정 종료 후 72시간까지 보낼 수 있어요.';
    }
    return null;
  }

  bool get _pending =>
      _selected != null && _journal.pending(_selected!.cardId) != null;
  bool get _canWrite =>
      _ready &&
      !_busy &&
      !_pending &&
      _windowMessage == null &&
      _selected != null &&
      !_journal.sent(_selected!.cardId);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _ready = false;
    });
    try {
      await _journal.load();
      final groupId = widget.meeting.clubId;
      final recipients = groupId == null
          ? <EncouragementRecipient>[]
          : await widget.repository.recipients(groupId);
      _journal.checkAccount();
      if (!mounted) return;
      setState(() {
        _recipients = recipients;
        _ready = true;
        _chooseNext();
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = _message(e);
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  void _chooseNext() {
    _select(_recipients.where((r) => !_journal.sent(r.cardId)).firstOrNull);
  }

  void _select(EncouragementRecipient? recipient) {
    if (recipient?.cardId == _selected?.cardId) return;
    final previous = _selected;
    if (previous != null && !_journal.sent(previous.cardId) && !_pending) {
      _drafts[previous.cardId] = (_tags.toList(), _text.text);
    }
    _selected = recipient;
    _tags.clear();
    _text.clear();
    if (recipient == null) return;
    final pending = _journal.pending(recipient.cardId);
    if (pending != null) {
      final body = pending['body'] as Map;
      _tags.addAll((body['tags'] as List).cast<String>());
      _text.text = body['text'] as String? ?? '';
    } else {
      final draft = _drafts[recipient.cardId];
      if (draft != null) {
        _tags.addAll(draft.$1);
        _text.text = draft.$2;
      }
    }
  }

  Future<void> _send() async {
    final recipient = _selected;
    if (_busy ||
        recipient == null ||
        (!_pending && (!_canWrite || _tags.isEmpty))) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await _journal.send(recipient.cardId, _tags.toList(), _text.text);
      if (!mounted) return;
      setState(() {
        _notice = '${recipient.name} 님에게 응원을 보냈어요';
        _chooseNext();
      });
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _message(e);
        if (e is ApiException && e.code == 'ENCOURAGEMENT_WINDOW_CLOSED') {
          _closed = true;
        }
        if (_journal.sent(recipient.cardId)) _chooseNext();
      });
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  String _message(Object e) => e is ApiException
      ? switch (e.code) {
          'ENCOURAGEMENT_FORBIDDEN' || 'MEMBERSHIP_REQUIRED' =>
            '같은 동호회에서 명함을 교환하고 함께 참가 확정한 회원에게만 보낼 수 있어요.',
          'ENCOURAGEMENT_EXISTS' => '이미 응원을 보낸 회원이에요.',
          'ENCOURAGEMENT_WINDOW_CLOSED' => '응원 작성 기간이 끝났어요.',
          'IDEMPOTENCY_CONFLICT' => '전송 요청을 확인하지 못했어요. 화면을 다시 열어 주세요.',
          _ =>
            e.uncertain ? '전송 결과를 확인하지 못했어요. 내용을 유지했으니 다시 확인해 주세요.' : e.message,
        }
      : '응원 정보를 저장하거나 불러오지 못했어요. 다시 시도해 주세요.';

  void _back() {
    if (_busy) return;
    Navigator.pop(
      context,
      _ready &&
          _recipients.isNotEmpty &&
          _recipients.every((r) => _journal.sent(r.cardId)),
    );
  }

  Widget _label(String value, {bool muted = false, bool medium = false}) =>
      Text(
        value,
        style:
            (medium
                    ? SiniearTypography.formMedium
                    : SiniearTypography.formRegular)
                .copyWith(
                  color: muted ? SiniearColors.navInactive : SiniearColors.text,
                ),
      );
  Widget _chip(
    String label, {
    required bool selected,
    required VoidCallback? onTap,
    String? hint,
  }) => Semantics(
    button: true,
    selected: selected,
    enabled: onTap != null,
    hint: hint,
    child: Material(
      color: selected ? SiniearColors.primary : SiniearColors.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: SiniearColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            label,
            style: SiniearTypography.formRegular.copyWith(
              color: selected
                  ? Colors.white
                  : onTap == null
                  ? SiniearColors.navInactive
                  : SiniearColors.text,
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final window = _windowMessage;
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: SiniearColors.border),
    );
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        backgroundColor: SiniearColors.background,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: InkWell(
                        onTap: _busy ? null : _back,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 0),
                          child: _label('‹ 지난 일정으로'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text('응원 후기 쓰기', style: SiniearTypography.formTitle),
                    const SizedBox(height: 24),
                    if (_notice != null) ...[
                      Semantics(
                        liveRegion: true,
                        child: SiniearSurface(
                          color: SiniearColors.tint,
                          bordered: false,
                          child: _label(_notice!),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                    if (_loading)
                      const Center(child: CircularProgressIndicator()),
                    if (_error != null) ...[
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          style: SiniearTypography.formRegular.copyWith(
                            color: Colors.red,
                          ),
                        ),
                      ),
                      if (!_ready && !_loading)
                        TextButton(
                          onPressed: _load,
                          child: const Text('다시 불러오기'),
                        ),
                      const SizedBox(height: 16),
                    ],
                    if (window != null) ...[
                      _label(window, muted: true),
                      const SizedBox(height: 16),
                    ],
                    _label(
                      '${widget.meeting.startAt == null ? '' : '${widget.meeting.startAt!.month}월 ${widget.meeting.startAt!.day}일 '}${widget.meeting.title}',
                      muted: true,
                    ),
                    const SizedBox(height: 8),
                    _label('응원할 회원', medium: true),
                    const SizedBox(height: 8),
                    if (_ready && _recipients.isEmpty)
                      _label('이 동호회 명함으로 교환한 회원이 없어요.', muted: true),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final recipient in _recipients)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: _chip(
                                recipient.name,
                                selected: _selected == recipient,
                                hint: _journal.sent(recipient.cardId)
                                    ? '전송 완료'
                                    : null,
                                onTap: _busy || _journal.sent(recipient.cardId)
                                    ? null
                                    : () => setState(() {
                                        _select(recipient);
                                        _error = null;
                                      }),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_ready &&
                        _recipients.isNotEmpty &&
                        _selected == null) ...[
                      const SizedBox(height: 8),
                      _label('모든 회원에게 응원을 보냈어요.', muted: true),
                    ],
                    if (_pending) ...[
                      const SizedBox(height: 16),
                      _label(
                        '이전에 보낸 요청의 결과를 확인해 주세요. 확인 중에는 내용을 변경할 수 없어요.',
                        muted: true,
                      ),
                    ],
                    const SizedBox(height: 24),
                    _label('응원 태그', medium: true),
                    const SizedBox(height: 16),
                    _label('필수로 1개 이상 선택해 주세요', muted: true),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 16,
                      children: [
                        for (final tag in encouragementTags.entries)
                          _chip(
                            tag.value,
                            selected: _tags.contains(tag.key),
                            onTap: !_canWrite
                                ? null
                                : () => setState(() {
                                    if (!_tags.add(tag.key)) {
                                      _tags.remove(tag.key);
                                    }
                                  }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    _label('응원 문구', medium: true),
                    const SizedBox(height: 8),
                    _label('선택 입력', muted: true),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _text,
                      enabled: _canWrite,
                      minLines: 3,
                      maxLines: 6,
                      style: SiniearTypography.formRegular,
                      decoration: InputDecoration(
                        constraints: const BoxConstraints(minHeight: 112),
                        hintText: '고마웠던 순간을 적어주세요',
                        hintStyle: SiniearTypography.formRegular.copyWith(
                          color: SiniearColors.navInactive,
                        ),
                        contentPadding: const EdgeInsets.all(16),
                        border: fieldBorder,
                        enabledBorder: fieldBorder,
                        disabledBorder: fieldBorder,
                        focusedBorder: fieldBorder.copyWith(
                          borderSide: const BorderSide(
                            color: SiniearColors.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _label(
                      '태그는 동호회 명함에 누적돼요\n응원 문구도 작성자와 날짜와 함께 공개돼요',
                      muted: true,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                child: FilledButtonTheme(
                  data: FilledButtonThemeData(
                    style: Theme.of(context).filledButtonTheme.style?.copyWith(
                      backgroundColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.disabled)
                            ? SiniearColors.border.withValues(alpha: .6)
                            : SiniearColors.primary,
                      ),
                      foregroundColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.disabled)
                            ? SiniearColors.text.withValues(alpha: .6)
                            : Colors.white,
                      ),
                    ),
                  ),
                  child: SiniearButton(
                    label: _pending ? '전송 결과 다시 확인' : '응원 보내기',
                    formTypography: true,
                    isLoading: _busy,
                    onPressed:
                        !_busy &&
                            _ready &&
                            (_pending || (_canWrite && _tags.isNotEmpty))
                        ? _send
                        : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
