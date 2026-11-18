import 'package:flutter/material.dart';
import '../../design_system/design_system.dart';
import 'call_page_parts.dart';
import 'calls_controller.dart';
import 'calls_data.dart';

class CallScheduleFormPage extends StatefulWidget {
  const CallScheduleFormPage({
    super.key,
    required this.controller,
    this.schedule,
  });
  final CallsController controller;
  final CallSchedule? schedule;
  @override
  State<CallScheduleFormPage> createState() => _CallScheduleFormPageState();
}

class _CallScheduleFormPageState extends State<CallScheduleFormPage> {
  late final Set<int> _days = {
    ...widget.schedule?.weekdays ?? [2, 4],
  };
  late int _hour = widget.schedule?.hour ?? 14;
  late int _minute = widget.schedule?.minute ?? 0;
  late bool _consented = widget.schedule?.consented ?? false;
  late bool _enabled = widget.schedule?.enabled ?? true;
  bool _dirty = false;
  bool _busy = false;
  bool _allowExit = false;
  String? _error;
  void _update(VoidCallback update) {
    if (_busy) return;
    setState(() {
      update();
      _dirty = true;
      _error = null;
    });
  }

  Future<void> _leave() async {
    if (_busy) return;
    final discard =
        !_dirty ||
        await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('설정을 그만둘까요?'),
                content: const Text('변경한 내용은 저장되지 않아요.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('계속 설정'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('변경 취소'),
                  ),
                ],
              ),
            ) ==
            true;
    if (mounted && discard) _pop();
  }

  void _pop() {
    setState(() => _allowExit = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  Future<void> _period() async {
    final afternoon = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('오전·오후 선택', style: SiniearTypography.formMedium),
              const SizedBox(height: 16),
              for (final pm in [false, true]) ...[
                SiniearChoiceButton(
                  label: pm ? '오후' : '오전',
                  selected: (_hour >= 12) == pm,
                  textStyle: SiniearTypography.formRegular,
                  onPressed: () => Navigator.pop(context, pm),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
    if (mounted && afternoon != null) {
      _update(() => _hour = _hour % 12 + (afternoon ? 12 : 0));
    }
  }

  Future<void> _time() async {
    final result = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _hour, minute: _minute),
      initialEntryMode: TimePickerEntryMode.input,
      helpText: '전화 받을 시간',
      cancelText: '취소',
      confirmText: '선택',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
        child: child!,
      ),
    );
    if (mounted && result != null) {
      _update(() {
        _hour = result.hour;
        _minute = result.minute;
      });
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    final draft = CallScheduleDraft(
      weekdays: _days,
      hour: _hour,
      minute: _minute,
      consented: _consented,
      enabled: _enabled,
    );
    final error = draft.validate(widget.controller.value);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.controller.save(draft, id: widget.schedule?.id);
      if (mounted) _pop();
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error is StateError
              ? error.message.toString()
              : '일정을 저장하지 못했어요. 다시 시도해 주세요.';
        });
      }
    }
  }

  Widget _timeField(String label, String value, VoidCallback onTap) =>
      Semantics(
        label: label,
        child: OutlinedButton(
          onPressed: _busy ? null : onTap,
          style: OutlinedButton.styleFrom(
            textStyle: SiniearTypography.formRegular,
            minimumSize: const Size(0, 56),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            alignment: Alignment.centerLeft,
            shape: const RoundedRectangleBorder(
              borderRadius: SiniearRadii.field,
            ),
            side: const BorderSide(color: SiniearColors.border),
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
      );
  @override
  Widget build(BuildContext context) => PopScope<void>(
    canPop: _allowExit || (!_dirty && !_busy),
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _leave();
    },
    child: Scaffold(
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CallPageHeader(
                    backLabel: '반복 일정으로 돌아가기',
                    title: '전화 일정 설정',
                    onBack: _busy ? null : _leave,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    '전화를 받을 요일과 시간을 선택해 주세요.\n선택한 요일마다 반복해서 전화드려요.',
                    style: SiniearTypography.formRegular,
                  ),
                  const SizedBox(height: 16),
                  const Text('반복 요일', style: SiniearTypography.formRegular),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var day = 1; day <= 7; day++)
                        SizedBox(
                          width: 80,
                          child: IgnorePointer(
                            ignoring: _busy,
                            child: SiniearChoiceButton(
                              label: callWeekdays[day - 1],
                              selected: _days.contains(day),
                              textStyle: SiniearTypography.formRegular,
                              onPressed: () => _update(() {
                                if (!_days.remove(day)) _days.add(day);
                              }),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('전화 받을 시간', style: SiniearTypography.formRegular),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final period = _timeField(
                        '오전·오후',
                        _hour >= 12 ? '오후' : '오전',
                        _period,
                      );
                      final time = _timeField(
                        '전화 시각',
                        '${_hour % 12 == 0 ? 12 : _hour % 12}:${_minute.toString().padLeft(2, '0')}',
                        _time,
                      );
                      return MediaQuery.textScalerOf(context).scale(16) > 24
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                period,
                                const SizedBox(height: 8),
                                time,
                              ],
                            )
                          : Row(
                              children: [
                                Expanded(child: period),
                                const SizedBox(width: 16),
                                Expanded(child: time),
                              ],
                            );
                    },
                  ),
                  const SizedBox(height: 16),
                  ValueListenableBuilder<CallsData>(
                    valueListenable: widget.controller,
                    builder: (context, data, _) => Container(
                      padding: const EdgeInsets.all(16),
                      decoration: const BoxDecoration(
                        color: SiniearColors.soft,
                        borderRadius: SiniearRadii.control,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '받을 전화번호 · 회원정보의 등록 번호',
                            style: SiniearTypography.formRegular,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${data.maskedPhone.isEmpty ? '등록 번호 없음' : data.maskedPhone} · ${data.phoneVerified ? '확인됨' : '확인 필요'}',
                            style: SiniearTypography.formRegular,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    checked: _consented,
                    label: '안부전화 수신 동의',
                    child: Material(
                      color: SiniearColors.tint,
                      borderRadius: SiniearRadii.control,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: _busy
                            ? null
                            : () => _update(() => _consented = !_consented),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Container(
                                width: 24,
                                height: 24,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: _consented
                                      ? SiniearColors.primary
                                      : SiniearColors.background,
                                  borderRadius: SiniearRadii.field,
                                  border: _consented
                                      ? null
                                      : Border.all(color: SiniearColors.border),
                                ),
                                child: _consented
                                    ? const Text(
                                        '✓',
                                        style: SiniearTypography.formRegular,
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 16),
                              const Expanded(
                                child: Text(
                                  '안부전화를 받는 것에 동의합니다.\n일정 등록에 필요한 동의예요.',
                                  style: SiniearTypography.formRegular,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '이 일정으로 전화 받기',
                          style: SiniearTypography.formRegular,
                        ),
                      ),
                      const SizedBox(width: 8),
                      IgnorePointer(
                        ignoring: _busy,
                        child: SiniearChoiceButton(
                          label: _enabled ? '켜짐' : '꺼짐',
                          selected: _enabled,
                          minWidth: 112,
                          textStyle: SiniearTypography.formRegular,
                          onPressed: () => _update(() => _enabled = !_enabled),
                        ),
                      ),
                    ],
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
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: CallPageFooter(
        label: '일정 저장',
        onPressed: _busy ? null : _save,
        loading: _busy,
      ),
    ),
  );
}
