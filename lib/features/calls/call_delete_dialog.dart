import 'package:flutter/material.dart';
import '../../design_system/design_system.dart';

class CallDeleteDialog extends StatefulWidget {
  const CallDeleteDialog({super.key, required this.onDelete});
  final Future<void> Function() onDelete;
  @override
  State<CallDeleteDialog> createState() => _CallDeleteDialogState();
}

class _CallDeleteDialogState extends State<CallDeleteDialog> {
  bool _busy = false;
  String? _error;
  Future<void> _delete() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onDelete();
      if (mounted) {
        setState(() => _busy = false);
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '삭제하지 못했어요. 다시 시도해 주세요.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Dialog(
      insetPadding: const EdgeInsets.all(24),
      backgroundColor: SiniearColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: SiniearRadii.control,
        side: BorderSide(color: SiniearColors.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 352, minHeight: 320),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('일정을 삭제할까요?', style: SiniearTypography.formMedium),
              const SizedBox(height: 16),
              const Text(
                '앞으로 이 일정으로 전화드리지 않아요.\n이미 진행 중인 통화는 종료되지 않아요.',
                style: SiniearTypography.formRegular,
              ),
              const SizedBox(height: 16),
              SiniearButton(
                label: '일정 삭제',
                onPressed: _busy ? null : _delete,
                formTypography: true,
                isLoading: _busy,
              ),
              const SizedBox(height: 16),
              SiniearButton(
                label: '유지하기',
                onPressed: _busy ? null : () => Navigator.pop(context),
                formTypography: true,
                variant: SiniearButtonVariant.secondary,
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
  );
}
