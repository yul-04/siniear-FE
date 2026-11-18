import 'package:flutter/material.dart';
import '../../design_system/design_system.dart';
import 'calls_data.dart';
import 'calls_controller.dart';
import 'call_schedule_form_page.dart';
import 'call_delete_dialog.dart';

class CallSchedulesPage extends StatelessWidget {
  const CallSchedulesPage({
    super.key,
    required this.data,
    required this.onToggle,
  });
  final CallsController data;
  final void Function(String, bool) onToggle;

  void _edit(BuildContext context, [CallSchedule? schedule]) =>
      Navigator.push<void>(
        context,
        MaterialPageRoute(
          settings: RouteSettings(
            name: schedule == null
                ? '/calls/schedules/create'
                : '/calls/schedules/${schedule.id}/edit',
          ),
          builder: (_) =>
              CallScheduleFormPage(controller: data, schedule: schedule),
        ),
      );
  void _delete(BuildContext context, CallSchedule schedule) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => CallDeleteDialog(onDelete: () => data.delete(schedule.id)),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ValueListenableBuilder<CallsData>(
            valueListenable: data,
            builder: (context, value, _) => ListView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.chevron_left, size: 16),
                    label: const Text('안부전화로 돌아가기'),
                    style: TextButton.styleFrom(
                      foregroundColor: SiniearColors.text,
                      textStyle: SiniearTypography.formRegular,
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 24),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text('반복 전화 일정', style: SiniearTypography.formTitle),
                const SizedBox(height: 24),
                const Text(
                  '켜진 일정에 맞춰 전화가 걸려와요.\n일정을 끄면 이후 발신이 중단돼요.',
                  style: SiniearTypography.formRegular,
                ),
                const SizedBox(height: 24),
                if (value.schedules.isEmpty)
                  const Text(
                    '등록된 전화 일정이 없어요.',
                    style: SiniearTypography.formMedium,
                  )
                else
                  for (final schedule in value.schedules) ...[
                    _ScheduleCard(
                      schedule: schedule,
                      onToggle: () => onToggle(schedule.id, !schedule.enabled),
                      onEdit: () => _edit(context, schedule),
                      onDelete: () => _delete(context, schedule),
                    ),
                    const SizedBox(height: 24),
                  ],
                const Text(
                  '일정 삭제는 앞으로의 예약에 적용돼요.\n이미 진행 중인 통화는 종료되지 않아요.',
                  style: SiniearTypography.formRegular,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: SiniearButton(
              label: '＋ 전화 일정 등록',
              formTypography: true,
              onPressed: () => _edit(context),
            ),
          ),
        ),
      ),
    ),
  );
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({
    required this.schedule,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });
  final CallSchedule schedule;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey(schedule.id),
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
    constraints: const BoxConstraints(minHeight: 224),
    decoration: BoxDecoration(
      borderRadius: SiniearRadii.control,
      border: Border.all(color: SiniearColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(schedule.repeat, style: SiniearTypography.formMedium),
        const SizedBox(height: 8),
        Text(schedule.time, style: SiniearTypography.formRegular),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                schedule.enabled ? '일정 켜짐' : '일정 꺼짐',
                style: SiniearTypography.formRegular,
              ),
            ),
            SiniearChoiceButton(
              label: schedule.enabled ? '끄기' : '켜기',
              selected: schedule.enabled,
              textStyle: SiniearTypography.formRegular,
              minWidth: 112,
              onPressed: onToggle,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: SiniearChoiceButton(
                label: '수정',
                selected: false,
                textStyle: SiniearTypography.formRegular,
                onPressed: onEdit,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: SiniearChoiceButton(
                label: '삭제',
                selected: false,
                textStyle: SiniearTypography.formRegular,
                onPressed: onDelete,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
