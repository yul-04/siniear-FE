import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../api/api_client.dart';
import '../../design_system/design_system.dart';
import '../explore/explore_data.dart';
import '../explore/club_meetings_data.dart';
import '../explore/club_account_scope.dart';
import 'meeting_data.dart';
import 'meeting_detail_page.dart';
import 'meeting_draft.dart';
import 'meeting_repository.dart';

class MeetingCreatePage extends StatefulWidget {
  const MeetingCreatePage({
    super.key,
    this.repository,
    this.initialDraft,
    this.district = '동작구',
    this.now,
    this.clubId,
    this.clubData = ClubMeetingsData.sample,
  });
  final MeetingRepository? repository;
  final MeetingDraft? initialDraft;
  final String district;
  final DateTime Function()? now;
  final String? clubId;
  final ClubMeetingsData clubData;
  @override
  State<MeetingCreatePage> createState() => _MeetingCreatePageState();
}

class _MeetingCreatePageState extends State<MeetingCreatePage> {
  late final _title = TextEditingController(text: widget.initialDraft?.title);
  late final _location = TextEditingController(
    text: widget.initialDraft?.location,
  );
  late final _description = TextEditingController(
    text: widget.initialDraft?.description,
  );
  MeetingRepository? _repository;
  bool get _isClub => widget.clubId != null;
  ClubMembership? get _club {
    final data = ClubAccountScope.maybeOf(context) ?? widget.clubData;
    for (final club in data.approvedClubs) {
      if (club.id == widget.clubId) return club;
    }
    return null;
  }

  bool _uncertain = false;
  bool get _apiMode => _repository?.isRemote == true;
  bool get _locked => _busy || _uncertain || (_isClub && _club == null);
  late MeetingInterest? _interest = widget.initialDraft?.interest;
  late int? _capacity = widget.initialDraft?.capacity;
  late DateTime? _startDate = widget.initialDraft?.startAt;
  late TimeOfDay? _startTime = _time(widget.initialDraft?.startAt);
  late DateTime? _endDate = widget.initialDraft?.endAt;
  late TimeOfDay? _endTime = _time(widget.initialDraft?.endAt);
  late DateTime? _deadlineDate = widget.initialDraft?.deadlineAt;
  late TimeOfDay? _deadlineTime = _time(widget.initialDraft?.deadlineAt);
  bool _dirty = false;
  bool _busy = false;
  bool _submitted = false;
  bool _allowExit = false;
  Map<String, String> _errors = {};
  String? _requestError;
  final _requestErrorKey = GlobalKey();
  final _keys = {
    for (final name in [
      'title',
      'interest',
      'start',
      'end',
      'deadline',
      'location',
      'capacity',
      'description',
    ])
      name: GlobalKey(),
  };

  static TimeOfDay? _time(DateTime? value) =>
      value == null ? null : TimeOfDay.fromDateTime(value);
  DateTime _now() => (widget.now ?? koreaNow)();
  DateTime? _combine(DateTime? date, TimeOfDay? time) =>
      date == null || time == null
      ? null
      : DateTime(date.year, date.month, date.day, time.hour, time.minute);
  MeetingDraft get _draft => MeetingDraft(
    title: _title.text,
    clubId: widget.clubId,
    interest: _interest,
    startAt: _combine(_startDate, _startTime),
    endAt: _combine(_isClub ? _endDate : _startDate, _endTime),
    deadlineAt: _combine(_deadlineDate, _deadlineTime),
    location: _location.text,
    capacity: _capacity,
    description: _description.text,
    district: widget.initialDraft?.district ?? widget.district,
  );
  Map<String, String> _validateDraft() {
    final errors = _draft.validate(_now(), apiContract: _apiMode);
    if (!_isClub) {
      if (_startDate == null) {
        errors['start'] = '모임 날짜를 선택해 주세요.';
      } else if (_startTime == null) {
        errors['start'] = '시작 시간을 선택해 주세요.';
      }
      if (_endTime == null) {
        errors['end'] = '종료 시간을 선택해 주세요.';
      } else if (_startDate == null) {
        errors.remove('end');
      }
    }
    return errors;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _repository ??=
        widget.repository ??
        MeetingRepositoryScope.maybeOf(context) ??
        InMemoryMeetingRepository(
          now: _now,
          memberships: () =>
              (ClubAccountScope.maybeOf(context) ?? widget.clubData)
                  .memberships,
        );
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _description.dispose();
    super.dispose();
  }

  void _update(VoidCallback update) {
    if (_locked) return;
    setState(() {
      update();
      _dirty = true;
      _requestError = null;
      if (_submitted) _errors = _validateDraft();
    });
  }

  void _changed(String _) => _update(() {});

  Future<void> _leave() async {
    if (_busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final discard =
        !_dirty ||
        await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('작성을 그만둘까요?'),
                content: const Text('입력한 내용은 저장되지 않아요.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('계속 작성'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('작성 취소'),
                  ),
                ],
              ),
            ) ==
            true;
    if (!mounted || !discard) return;
    setState(() => _allowExit = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && Navigator.of(context).canPop()) Navigator.pop(context);
    });
  }

  Future<void> _interestPicker() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final selected = await showModalBottomSheet<MeetingInterest>(
      context: context,
      useSafeArea: true,
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('관심사 선택', style: SiniearTypography.formMedium),
              const SizedBox(height: 16),
              for (final interest in MeetingInterest.values.where(
                (value) => value != MeetingInterest.all,
              )) ...[
                SiniearChoiceButton(
                  label: interest.label,
                  selected: _interest == interest,
                  formTypography: true,
                  onPressed: () => Navigator.pop(context, interest),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
    if (mounted && selected != null) _update(() => _interest = selected);
  }

  Future<void> _capacityPicker() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final selected = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      builder: (context) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('모집 인원 선택', style: SiniearTypography.formMedium),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: 30,
                itemBuilder: (context, index) => ListTile(
                  title: Text(
                    '${index + 1}명',
                    style: SiniearTypography.formRegular,
                  ),
                  selected: _capacity == index + 1,
                  selectedTileColor: SiniearColors.tint,
                  onTap: () => Navigator.pop(context, index + 1),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (mounted && selected != null) _update(() => _capacity = selected);
  }

  Future<void> _pickDate(String group) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final now = _now();
    final current = switch (group) {
      'start' => _startDate,
      'end' => _endDate,
      _ => _deadlineDate,
    };
    final first = DateUtils.dateOnly(now);
    final last = DateTime(now.year + 5, 12, 31);
    var initial = current ?? _startDate ?? now.add(const Duration(days: 1));
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final selected = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: '날짜 선택',
      cancelText: '취소',
      confirmText: '선택',
    );
    if (mounted && selected != null) {
      _update(() {
        switch (group) {
          case 'start':
            _startDate = selected;
          case 'end':
            _endDate = selected;
          default:
            _deadlineDate = selected;
        }
      });
    }
  }

  Future<void> _pickTime(String group) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final current = switch (group) {
      'start' => _startTime,
      'end' => _endTime,
      _ => _deadlineTime,
    };
    final selected = await showTimePicker(
      context: context,
      initialTime: current ?? const TimeOfDay(hour: 10, minute: 0),
      initialEntryMode: TimePickerEntryMode.input,
      helpText: '시간 선택',
      cancelText: '취소',
      confirmText: '선택',
    );
    if (mounted && selected != null) {
      _update(() {
        switch (group) {
          case 'start':
            _startTime = selected;
          case 'end':
            _endTime = selected;
          default:
            _deadlineTime = selected;
        }
      });
    }
  }

  Future<void> _submit() async {
    if (_locked) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final draft = _draft;
    final errors = _validateDraft();
    setState(() {
      _submitted = true;
      _errors = errors;
      _requestError = null;
    });
    if (errors.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _keys[errors.keys.first]?.currentContext;
        if (mounted && target != null) {
          Scrollable.ensureVisible(
            target,
            alignment: 0.05,
            duration: const Duration(milliseconds: 200),
          );
        }
      });
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await _repository!.create(draft);
      if (!mounted) return;
      if (_isClub) {
        setState(() => _allowExit = true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.pop(context, result.meeting);
        });
        return;
      }
      Navigator.of(context).pushReplacement<void, MeetingDetail>(
        MaterialPageRoute(
          settings: RouteSettings(name: '/meeting/${result.meeting.id}'),
          builder: (_) => MeetingDetailPage(
            meeting: result.meeting,
            repository: _repository,
          ),
        ),
        result: result.meeting,
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _uncertain = error is ApiException && error.uncertain;
          _requestError = _uncertain
              ? '게시 결과를 확인하지 못했어요. 중복 게시를 막기 위해 목록으로 돌아가 새로고침해 주세요.'
              : error is MeetingRequestException
              ? error.message
              : '게시하지 못했어요. 입력한 내용을 확인하고 다시 시도해 주세요.';
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final target = _requestErrorKey.currentContext;
          if (mounted && target != null) {
            Scrollable.ensureVisible(target, alignment: 0.5);
          }
        });
      }
    }
  }

  Widget _pair(String group, String label, DateTime? date, TimeOfDay? time) =>
      _DateTimeFields(
        key: _keys[group],
        label: label,
        date: date,
        time: time,
        error: _errors[group],
        enabled: !_locked,
        onDate: () => _pickDate(group),
        onTime: () => _pickTime(group),
      );

  @override
  Widget build(BuildContext context) => PopScope<MeetingDetail>(
    canPop: _allowExit || (!_dirty && !_busy),
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _leave();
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
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _busy ? null : _leave,
                        icon: const Icon(Icons.chevron_left, size: 12),
                        label: Text(
                          _isClub ? '동호회 선택으로 돌아가기' : '번개모임 탐색으로 돌아가기',
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: SiniearColors.text,
                          textStyle: SiniearTypography.formRegular,
                          alignment: Alignment.centerLeft,
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 24),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isClub ? '동호회 모임 만들기' : '번개모임 만들기',
                      style: SiniearTypography.formTitle,
                    ),
                    const SizedBox(height: 16),
                    if (_isClub) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: SiniearColors.tint,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _club?.name ?? '가입 승인이 필요한 동호회예요.',
                              style: SiniearTypography.formRegular,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _apiMode
                                  ? '이 동호회의 일정으로 게시돼요.'
                                  : '이 동호회 회원만 참여할 수 있어요.',
                              style: SiniearTypography.formRegular,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    SiniearTextField(
                      key: _keys['title'],
                      label: '모임 이름',
                      hintText: '예: 아침 공원 산책',
                      hintStyle: SiniearTypography.formRegular.copyWith(
                        color: SiniearColors.navInactive,
                      ),
                      controller: _title,
                      onChanged: _changed,
                      enabled: !_locked,
                      errorText: _errors['title'],
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 16),
                    if (!_apiMode) ...[
                      _PickerField(
                        key: _keys['interest'],
                        label: '관심사',
                        value: _interest?.label ?? '산책 · 취미 · 운동 중 선택',
                        onTap: _locked ? null : _interestPicker,
                        error: _errors['interest'],
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (_isClub) ...[
                      _pair('start', '시작', _startDate, _startTime),
                      const SizedBox(height: 16),
                      _pair('end', '종료', _endDate, _endTime),
                    ] else ...[
                      _PickerField(
                        key: _keys['start'],
                        label: '날짜',
                        value: _dateText(_startDate),
                        onTap: _locked ? null : () => _pickDate('start'),
                        error: _startDate == null ? _errors['start'] : null,
                      ),
                      const SizedBox(height: 16),
                      _ResponsiveFieldPair(
                        first: _PickerField(
                          label: '시작 시간',
                          value: _timeText(_startTime),
                          onTap: _locked ? null : () => _pickTime('start'),
                          error: _startDate != null ? _errors['start'] : null,
                        ),
                        second: _PickerField(
                          key: _keys['end'],
                          label: '종료 시간',
                          value: _timeText(_endTime),
                          onTap: _locked ? null : () => _pickTime('end'),
                          error: _errors['end'],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _pair('deadline', '신청 마감', _deadlineDate, _deadlineTime),
                    const SizedBox(height: 16),
                    SiniearTextField(
                      key: _keys['location'],
                      label: '모임 장소',
                      hintText: '장소나 주소를 입력하세요',
                      controller: _location,
                      onChanged: _changed,
                      enabled: !_locked,
                      errorText: _errors['location'],
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 16),
                    _PickerField(
                      key: _keys['capacity'],
                      label: '모집 인원',
                      value: _capacity == null
                          ? '참가할 인원을 선택하세요'
                          : '$_capacity명',
                      onTap: _locked ? null : _capacityPicker,
                      error: _errors['capacity'],
                    ),
                    const SizedBox(height: 16),
                    SiniearTextField(
                      key: _keys['description'],
                      label: '모임 소개',
                      hintText: '어떤 활동을 함께하나요?\n준비물과 참가비도 알려주세요.',
                      controller: _description,
                      onChanged: _changed,
                      enabled: !_locked,
                      multiline: true,
                      multilineMinLines: _isClub ? 2 : 4,
                      multilineMinHeight: _isClub ? 88 : 120,
                      contentPadding: _isClub
                          ? const EdgeInsets.fromLTRB(16, 15, 16, 25)
                          : null,
                      maxLength: 5000,
                      counterText: '',
                      errorText: _errors['description'],
                    ),
                    const SizedBox(height: 8),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final labels = [
                          const Text(
                            '최대 5,000자',
                            style: SiniearTypography.formRegular,
                          ),
                          Text(
                            '${_description.text.characters.length} / 5,000',
                            style: SiniearTypography.formRegular,
                          ),
                        ];
                        if (constraints.maxWidth < 320 ||
                            MediaQuery.textScalerOf(context).scale(16) > 20) {
                          return Wrap(
                            spacing: 16,
                            runSpacing: 8,
                            children: labels,
                          );
                        }
                        return Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: labels,
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '${_isClub ? '가입한 회원 누구나 일정을 게시할 수 있어요.' : '누구나 번개모임을 새로 만들 수 있어요.'}\n종료는 시작 이후로 설정해 주세요.\n신청 마감은 시작 시각을 넘길 수 없어요.',
                      style: SiniearTypography.formRegular,
                    ),
                    if (_requestError != null) ...[
                      const SizedBox(height: 16),
                      Semantics(
                        key: _requestErrorKey,
                        liveRegion: true,
                        child: Text(
                          _requestError!,
                          style: SiniearTypography.formRegular.copyWith(
                            color: SiniearColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SafeArea(
            top: false,
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  child: SiniearButton(
                    label: _busy
                        ? '게시 중…'
                        : (_isClub ? '동호회에 모임 게시하기' : '번개모임 게시하기'),
                    formTypography: true,
                    onPressed: _locked ? null : _submit,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

String _dateText(DateTime? date) => date == null
    ? '날짜 선택'
    : '${date.year}.${date.month.toString().padLeft(2, '0')}.${date.day.toString().padLeft(2, '0')}';
String _timeText(TimeOfDay? time) => time == null
    ? '시간 선택'
    : '${time.hour < 12 ? '오전' : '오후'} ${time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod}:${time.minute.toString().padLeft(2, '0')}';

class _ResponsiveFieldPair extends StatelessWidget {
  const _ResponsiveFieldPair({required this.first, required this.second});
  final Widget first;
  final Widget second;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 320 ||
          MediaQuery.textScalerOf(context).scale(16) > 20) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [first, const SizedBox(height: 16), second],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: first),
          const SizedBox(width: 16),
          Expanded(child: second),
        ],
      );
    },
  );
}

class _DateTimeFields extends StatelessWidget {
  const _DateTimeFields({
    super.key,
    required this.label,
    required this.date,
    required this.time,
    required this.enabled,
    required this.onDate,
    required this.onTime,
    this.error,
  });
  final String label;
  final DateTime? date;
  final TimeOfDay? time;
  final bool enabled;
  final VoidCallback onDate;
  final VoidCallback onTime;
  final String? error;
  @override
  Widget build(BuildContext context) {
    final dateField = _PickerField(
      label: '$label 날짜',
      value: _dateText(date),
      onTap: enabled ? onDate : null,
    );
    final timeField = _PickerField(
      label: '$label 시간',
      value: _timeText(time),
      onTap: enabled ? onTime : null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ResponsiveFieldPair(first: dateField, second: timeField),
        if (error != null) ...[
          const SizedBox(height: 8),
          Text(
            error!,
            style: SiniearTypography.formRegular.copyWith(
              color: SiniearColors.danger,
            ),
          ),
        ],
      ],
    );
  }
}

class _PickerField extends StatelessWidget {
  const _PickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.error,
  });
  final String label;
  final String value;
  final VoidCallback? onTap;
  final String? error;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: SiniearTypography.formRegular),
      const SizedBox(height: 8),
      Semantics(
        label: label,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            textStyle: SiniearTypography.formRegular,
            minimumSize: const Size(0, 56),
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            shape: const RoundedRectangleBorder(
              borderRadius: SiniearRadii.field,
            ),
            side: BorderSide(
              color: error == null
                  ? SiniearColors.border
                  : SiniearColors.danger,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Text(value)),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_drop_down, size: 12),
            ],
          ),
        ),
      ),
      if (error != null) ...[
        const SizedBox(height: 8),
        Text(
          error!,
          style: SiniearTypography.formRegular.copyWith(
            color: SiniearColors.danger,
          ),
        ),
      ],
    ],
  );
}
