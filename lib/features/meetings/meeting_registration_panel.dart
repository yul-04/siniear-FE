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
    final busy = controller.registrationBusy;
    final full = snapshot.participants >= snapshot.meeting.capacity;
    final started = snapshot.meeting.isStarted;
    final closed = snapshot.meeting.registrationClosed;
    final action = busy
        ? (confirmed ? '취소 처리 중…' : '신청 중…')
        : confirmed
        ? '참가 취소'
        : '참가 신청';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
          variant: confirmed || busy
              ? SiniearButtonVariant.secondary
              : SiniearButtonVariant.primary,
          onPressed: busy || started || (!confirmed && (full || closed))
              ? null
              : confirmed
              ? onCancel
              : () => controller.changeRegistration(cancel: false),
        ),
      ],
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
