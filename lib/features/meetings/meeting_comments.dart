import 'package:flutter/material.dart';
import '../../design_system/design_system.dart';
import 'meeting_controller.dart';
import 'meeting_data.dart';
import 'meeting_registration_panel.dart';

class MeetingComments extends StatefulWidget {
  const MeetingComments({super.key, required this.controller});
  final MeetingController controller;
  @override
  State<MeetingComments> createState() => _MeetingCommentsState();
}

class _MeetingCommentsState extends State<MeetingComments> {
  final _comment = TextEditingController();
  final _reply = TextEditingController();
  final _replyFocus = FocusNode();
  String? _replyParent;
  @override
  void initState() {
    super.initState();
    final roots = widget.controller.snapshot.comments.where(
      (comment) => comment.isOrganizer && !comment.deleted,
    );
    if (roots.isNotEmpty) _replyParent = roots.first.id;
  }

  @override
  void dispose() {
    _comment.dispose();
    _reply.dispose();
    _replyFocus.dispose();
    super.dispose();
  }

  Future<void> _send({bool reply = false}) async {
    final input = reply ? _reply : _comment;
    final ok = await widget.controller.saveComment(
      input.text,
      parentId: reply ? _replyParent : null,
    );
    if (mounted && ok) {
      input.clear();
      FocusManager.instance.primaryFocus?.unfocus();
    }
  }

  void _edit(MeetingComment comment) => showDialog<void>(
    context: context,
    builder: (_) =>
        _EditCommentDialog(controller: widget.controller, comment: comment),
  );
  void _delete(MeetingComment comment) => showDialog<void>(
    context: context,
    builder: (_) =>
        _DeleteCommentDialog(controller: widget.controller, comment: comment),
  );

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final comments = controller.snapshot.comments;
    final roots = comments.where((comment) => comment.parentId == null);
    final count = comments.where((comment) => !comment.deleted).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('댓글 $count', style: SiniearTypography.formMedium),
        const SizedBox(height: 16),
        for (final comment in roots) ...[
          if (!comment.deleted ||
              comments.any(
                (reply) => reply.parentId == comment.id && !reply.deleted,
              )) ...[
            _CommentTile(
              comment: comment,
              isOwn: comment.authorId == controller.repository.currentUserId,
              busy: controller.commentBusy,
              onEdit: () => _edit(comment),
              onDelete: () => _delete(comment),
              onReply: () {
                setState(() => _replyParent = comment.id);
                _replyFocus.requestFocus();
              },
            ),
            for (final reply in comments.where(
              (reply) => reply.parentId == comment.id && !reply.deleted,
            )) ...[
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.only(left: 48),
                child: _CommentTile(
                  comment: reply,
                  isOwn: reply.authorId == controller.repository.currentUserId,
                  busy: controller.commentBusy,
                  onEdit: () => _edit(reply),
                  onDelete: () => _delete(reply),
                ),
              ),
            ],
            if (_replyParent == comment.id && !comment.deleted) ...[
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.only(left: 48),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: SiniearColors.soft,
                    borderRadius: SiniearRadii.field,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${comment.author}님에게 답글',
                        style: SiniearTypography.formRegular,
                      ),
                      const SizedBox(height: 8),
                      _Composer(
                        controller: _reply,
                        focusNode: _replyFocus,
                        hint: '답글을 입력하세요',
                        inputKey: const ValueKey('reply-input'),
                        busy: controller.commentBusy,
                        onSend: () => _send(reply: true),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
          ],
        ],
        _Composer(
          controller: _comment,
          hint: '댓글을 입력하세요',
          inputKey: const ValueKey('comment-input'),
          busy: controller.commentBusy,
          onSend: () => _send(),
        ),
        if (controller.commentError != null) ...[
          const SizedBox(height: 8),
          Text(
            controller.commentError!,
            style: SiniearTypography.formRegular.copyWith(
              color: SiniearColors.danger,
            ),
          ),
        ],
      ],
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.hint,
    required this.inputKey,
    required this.busy,
    required this.onSend,
    this.focusNode,
  });
  final TextEditingController controller;
  final String hint;
  final Key inputKey;
  final bool busy;
  final VoidCallback onSend;
  final FocusNode? focusNode;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final input = _CommentInput(
        key: inputKey,
        controller: controller,
        hint: hint,
        enabled: !busy,
        focusNode: focusNode,
      );
      final button = SiniearButton(
        label: '등록',
        formTypography: true,
        onPressed: busy ? null : onSend,
      );
      if (constraints.maxWidth < 240 ||
          MediaQuery.textScalerOf(context).scale(16) > 20) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [input, const SizedBox(height: 8), button],
        );
      }
      return Row(
        children: [
          Expanded(child: input),
          const SizedBox(width: 8),
          SizedBox(width: 80, child: button),
        ],
      );
    },
  );
}

class _CommentInput extends StatelessWidget {
  const _CommentInput({
    super.key,
    required this.controller,
    required this.hint,
    this.enabled = true,
    this.focusNode,
    this.multiline = false,
  });
  final TextEditingController controller;
  final String hint;
  final bool enabled;
  final FocusNode? focusNode;
  final bool multiline;
  @override
  Widget build(BuildContext context) => Semantics(
    label: hint,
    child: TextField(
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      style: SiniearTypography.formRegular,
      minLines: multiline ? 4 : null,
      maxLines: multiline ? null : 1,
      maxLength: 5000,
      decoration: InputDecoration(
        hintText: hint,
        counterText: '',
        hintStyle: SiniearTypography.formRegular.copyWith(
          color: SiniearColors.navInactive,
        ),
        contentPadding: EdgeInsets.fromLTRB(16, 15, 16, multiline ? 7 : 15),
        constraints: BoxConstraints(minHeight: multiline ? 120 : 56),
      ),
    ),
  );
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({
    required this.comment,
    required this.isOwn,
    required this.busy,
    required this.onEdit,
    required this.onDelete,
    this.onReply,
  });
  final MeetingComment comment;
  final bool isOwn;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onReply;
  @override
  Widget build(BuildContext context) {
    final controls = !comment.deleted && (isOwn || onReply != null);
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${comment.author}${isOwn
              ? ' · 나'
              : comment.isOrganizer
              ? ' · 작성자'
              : ''}${comment.edited ? ' · 수정됨' : ''}',
          style: SiniearTypography.formRegular,
        ),
        const SizedBox(height: 8),
        Text(
          comment.deleted ? '삭제된 댓글이에요.' : comment.body,
          style: SiniearTypography.formRegular,
        ),
        if (controls) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (isOwn) ...[
                _CommentAction(label: '수정', onPressed: busy ? null : onEdit),
                _CommentAction(label: '삭제', onPressed: busy ? null : onDelete),
              ] else
                _CommentAction(
                  label: '답글 달기',
                  tint: true,
                  onPressed: busy ? null : onReply,
                ),
            ],
          ),
        ],
      ],
    );
    return isOwn
        ? Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: SiniearColors.soft,
              borderRadius: SiniearRadii.control,
            ),
            child: content,
          )
        : content;
  }
}

class _CommentAction extends StatelessWidget {
  const _CommentAction({
    required this.label,
    required this.onPressed,
    this.tint = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool tint;
  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      textStyle: SiniearTypography.formRegular,
      minimumSize: Size(tint ? 112 : 80, 48),
      padding: const EdgeInsets.all(8),
      backgroundColor: tint ? SiniearColors.tint : SiniearColors.background,
      side: BorderSide(color: tint ? Colors.transparent : SiniearColors.border),
      shape: RoundedRectangleBorder(
        borderRadius: tint ? SiniearRadii.field : SiniearRadii.control,
      ),
    ),
    child: Text(label),
  );
}

class _EditCommentDialog extends StatefulWidget {
  const _EditCommentDialog({required this.controller, required this.comment});
  final MeetingController controller;
  final MeetingComment comment;
  @override
  State<_EditCommentDialog> createState() => _EditCommentDialogState();
}

class _EditCommentDialogState extends State<_EditCommentDialog> {
  late final _input = TextEditingController(text: widget.comment.body);
  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) => MeetingDialogFrame(
      minHeight: 400,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('댓글 수정', style: SiniearTypography.formMedium),
          const SizedBox(height: 16),
          Text(
            '${widget.comment.author} · 내 댓글',
            style: SiniearTypography.formRegular,
          ),
          const SizedBox(height: 16),
          _CommentInput(
            key: const ValueKey('edit-comment-input'),
            controller: _input,
            hint: '수정할 댓글',
            multiline: true,
            enabled: !widget.controller.commentBusy,
          ),
          const SizedBox(height: 16),
          if (widget.controller.commentError != null)
            Text(
              widget.controller.commentError!,
              style: SiniearTypography.formRegular.copyWith(
                color: SiniearColors.danger,
              ),
            ),
          SiniearButton(
            label: '수정 저장',
            formTypography: true,
            onPressed: widget.controller.commentBusy
                ? null
                : () async {
                    final ok = await widget.controller.saveComment(
                      _input.text,
                      id: widget.comment.id,
                    );
                    if (context.mounted && ok) Navigator.pop(context);
                  },
          ),
          const SizedBox(height: 16),
          SiniearButton(
            label: '취소',
            formTypography: true,
            variant: SiniearButtonVariant.secondary,
            onPressed: widget.controller.commentBusy
                ? null
                : () => Navigator.pop(context),
          ),
        ],
      ),
    ),
  );
}

class _DeleteCommentDialog extends StatelessWidget {
  const _DeleteCommentDialog({required this.controller, required this.comment});
  final MeetingController controller;
  final MeetingComment comment;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => MeetingDialogFrame(
      minHeight: 352,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('댓글을 삭제할까요?', style: SiniearTypography.formMedium),
          const SizedBox(height: 16),
          Text('“${comment.body}”', style: SiniearTypography.formRegular),
          const SizedBox(height: 16),
          const Text(
            '삭제하면 댓글 목록에서 사라져요.',
            style: SiniearTypography.formRegular,
          ),
          const SizedBox(height: 16),
          if (controller.commentError != null)
            Text(
              controller.commentError!,
              style: SiniearTypography.formRegular.copyWith(
                color: SiniearColors.danger,
              ),
            ),
          SiniearButton(
            label: '댓글 삭제',
            formTypography: true,
            onPressed: controller.commentBusy
                ? null
                : () async {
                    final ok = await controller.deleteComment(comment.id);
                    if (context.mounted && ok) Navigator.pop(context);
                  },
          ),
          const SizedBox(height: 16),
          SiniearButton(
            label: '유지하기',
            formTypography: true,
            variant: SiniearButtonVariant.secondary,
            onPressed: controller.commentBusy
                ? null
                : () => Navigator.pop(context),
          ),
        ],
      ),
    ),
  );
}
