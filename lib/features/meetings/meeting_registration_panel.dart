import 'package:flutter/material.dart';
import '../../design_system/design_system.dart';
import 'meeting_controller.dart';
import 'meeting_data.dart';

class MeetingRegistrationPanel extends StatelessWidget {
  const MeetingRegistrationPanel({
    super.key,
    required this.controller,
    required this.onCancel,
  });
  final MeetingController controller;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final snapshot = controller.snapshot;
    final confirmed = snapshot.registration == MeetingRegistration.confirmed;
    final canceled = snapshot.registration == MeetingRegistration.canceled;
    final busy = controller.registrationBusy;
    final full = snapshot.participants >= snapshot.meeting.capacity;
    final started = snapshot.meeting.isStarted;
    final closed = snapshot.meeting.registrationClosed;
    final title = busy
        ? (confirmed ? '취소 처리 중이에요' : '신청 중이에요')
        : confirmed
        ? '신청 완료'
        : canceled
        ? '신청 취소됨'
        : started
        ? '이미 시작된 모임이에요'
        : closed
        ? '신청할 수 없는 모임이에요'
        : full
        ? '모집이 마감됐어요'
        : '아직 신청하지 않았어요';
    final help = busy
        ? (confirmed ? '처리가 끝날 때까지 기다려 주세요.' : '신청 결과를 확인하고 있어요.')
        : confirmed
        ? (started ? '모임 시작 전까지만 취소할 수 있어요.' : '시작 전까지 신청을 취소할 수 있어요.')
        : canceled
        ? '모집 중이면 다시 신청할 수 있어요.'
        : '잔여 정원 확인 후 신청이 확정돼요.';
    final action = busy
        ? (confirmed ? '취소 처리 중…' : '신청 중…')
        : confirmed
        ? '참가 신청 취소'
        : canceled
        ? '다시 신청'
        : '참가 신청';
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 152),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(title, style: SiniearTypography.formMedium),
          ),
          const SizedBox(height: 16),
          Text(help, style: SiniearTypography.formRegular),
          const SizedBox(height: 16),
          if (controller.registrationError != null) ...[
            Text(
              controller.registrationError!,
              style: SiniearTypography.formRegular.copyWith(
                color: SiniearColors.danger,
              ),
            ),
            const SizedBox(height: 8),
          ],
          SiniearButton(
            label: action,
            formTypography: true,
            variant: confirmed || canceled || busy
                ? SiniearButtonVariant.secondary
                : SiniearButtonVariant.primary,
            onPressed: busy || started || (!confirmed && (full || closed))
                ? null
                : confirmed
                ? onCancel
                : () => controller.changeRegistration(cancel: false),
          ),
        ],
      ),
    );
  }
}

class MeetingDialogFrame extends StatelessWidget {
  const MeetingDialogFrame({
    super.key,
    required this.child,
    required this.minHeight,
  });
  final Widget child;
  final double minHeight;
  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: SiniearColors.background,
    insetPadding: const EdgeInsets.all(24),
    shape: const RoundedRectangleBorder(
      borderRadius: SiniearRadii.control,
      side: BorderSide(color: SiniearColors.border),
    ),
    child: SizedBox(
      width: 352,
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Padding(padding: const EdgeInsets.all(24), child: child),
        ),
      ),
    ),
  );
}

class MeetingCancelDialog extends StatelessWidget {
  const MeetingCancelDialog({super.key, required this.meeting});
  final MeetingDetail meeting;

  @override
  Widget build(BuildContext context) => MeetingDialogFrame(
    minHeight: 448,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('신청을 취소할까요?', style: SiniearTypography.formMedium),
        const SizedBox(height: 16),
        Text(meeting.title, style: SiniearTypography.formMedium),
        const SizedBox(height: 16),
        Text(meeting.when, style: SiniearTypography.formRegular),
        const SizedBox(height: 16),
        const Text(
          '시작 전까지만 취소할 수 있어요.\n취소가 완료되면 참가 인원이 줄어들어요.',
          style: SiniearTypography.formRegular,
        ),
        const SizedBox(height: 16),
        SiniearButton(
          label: '참가 신청 취소',
          formTypography: true,
          onPressed: () => Navigator.pop(context, true),
        ),
        const SizedBox(height: 16),
        SiniearButton(
          label: '신청 유지하기',
          formTypography: true,
          variant: SiniearButtonVariant.secondary,
          onPressed: () => Navigator.pop(context, false),
        ),
      ],
    ),
  );
}
