import 'package:flutter/material.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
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
  final _reply = TextEditingController();
  final _replyFocus = FocusNode();
  final _expanded = <String>{};
  String? _replyParent;
  @override
  void dispose() {
    _reply.dispose();
    _replyFocus.dispose();
    super.dispose();
  }

  Future<void> _compose() =>
      showMeetingCommentComposer(context, widget.controller);

  void _action(MeetingComment comment, SiniearCommentAction action) {
    if (widget.controller.commentBusy) return;
    showDialog<void>(
      context: context,
      builder: (_) => action == SiniearCommentAction.edit
          ? _EditCommentDialog(controller: widget.controller, comment: comment)
          : _DeleteCommentDialog(
              controller: widget.controller,
              comment: comment,
            ),
    );
  }

  Widget _tile(
    MeetingComment comment, {
    bool isReply = false,
    List<MeetingComment> replies = const [],
  }) {
    final own = comment.authorId == widget.controller.repository.currentUserId;
    return SiniearCommentItem(
      key: ValueKey('comment-${comment.id}'),
      initial: comment.author.isEmpty ? '?' : comment.author.characters.first,
      author:
          '${comment.author}${own
              ? ' · 나'
              : comment.isOrganizer
              ? (widget.controller.snapshot.meeting.clubId == null ? ' · 작성자' : ' · 개설자')
              : ''}${comment.edited ? ' · 수정됨' : ''}',
      content: comment.deleted ? '삭제된 댓글이에요.' : comment.body,
      time: comment.edited ? '수정됨' : '',
      isReply: isReply,
      onReply: () {
        if (comment.deleted || widget.controller.commentBusy) return;
        setState(() {
          _replyParent = comment.parentId ?? comment.id;
          _reply.clear();
        });
        _replyFocus.requestFocus();
      },
      onAction: own && !comment.deleted && !widget.controller.commentBusy
          ? (a) => _action(comment, a)
          : null,
      replyCount: replies.length,
      repliesExpanded: _expanded.contains(comment.id),
      onToggleReplies: () => setState(() {
        if (!_expanded.add(comment.id)) _expanded.remove(comment.id);
      }),
      replies: [for (final reply in replies) _tile(reply, isReply: true)],
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final comments = controller.snapshot.comments;
    final roots = comments.where((comment) => comment.parentId == null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '댓글 ${comments.where((c) => !c.deleted).length}',
                style: SiniearTypography.formMedium,
              ),
            ),
            Text(
              '작성순',
              style: SiniearTypography.formRegular.copyWith(
                color: SiniearColors.navInactive,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        SiniearCommentEntry(
          initial:
              comments
                  .where(
                    (c) => c.authorId == controller.repository.currentUserId,
                  )
                  .firstOrNull
                  ?.author
                  .characters
                  .firstOrNull ??
              '나',
          onTap: () {
            if (!controller.commentBusy) _compose();
          },
        ),
        const SizedBox(height: 24),
        for (final comment in roots) ...[
          if (!comment.deleted ||
              comments.any((r) => r.parentId == comment.id && !r.deleted)) ...[
            _tile(
              comment,
              replies: comments
                  .where((r) => r.parentId == comment.id && !r.deleted)
                  .toList(),
            ),
            if (_replyParent == comment.id && !comment.deleted) ...[
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.only(left: 56),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${comment.author}님에게 답글',
                      style: SiniearTypography.formRegular.copyWith(
                        color: SiniearColors.navInactive,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _CommentInput(
                      key: const ValueKey('reply-input'),
                      controller: _reply,
                      focusNode: _replyFocus,
                      hint: '${comment.author}님에게 답글…',
                      enabled: !controller.commentBusy,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: controller.commentBusy
                                ? null
                                : () => setState(() => _replyParent = null),
                            child: const Text('취소'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SiniearButton(
                            label: '답글 등록',
                            onPressed: controller.commentBusy
                                ? null
                                : () async {
                                    final ok = await controller.saveComment(
                                      _reply.text,
                                      parentId: comment.id,
                                    );
                                    if (mounted && ok) {
                                      setState(() {
                                        _replyParent = null;
                                        _reply.clear();
                                        _expanded.add(comment.id);
                                      });
                                    }
                                  },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
          ],
        ],
        if (controller.commentError != null && _replyParent != null)
          Text(
            controller.commentError!,
            style: SiniearTypography.formRegular.copyWith(
              color: SiniearColors.danger,
            ),
          ),
        if (controller.commentsLoadError != null) ...[
          Text(
            controller.commentsLoadError!,
            style: SiniearTypography.formRegular.copyWith(
              color: SiniearColors.danger,
            ),
          ),
          TextButton(
            onPressed: controller.loading || controller.commentBusy
                ? null
                : controller.reload,
            child: const Text('댓글 다시 불러오기'),
          ),
        ],
      ],
    );
  }
}

class _CommentInput extends StatelessWidget {
  const _CommentInput({
    super.key,
    required this.controller,
    required this.hint,
    this.enabled = true,
    this.focusNode,
    this.multiline = false,
    this.compact = false,
  });
  final TextEditingController controller;
  final String hint;
  final bool enabled;
  final FocusNode? focusNode;
  final bool multiline;
  final bool compact;
  @override
  Widget build(BuildContext context) => Semantics(
    label: hint,
    child: TextField(
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      style: SiniearTypography.formRegular,
      minLines: multiline ? (compact ? 2 : 4) : null,
      maxLines: multiline ? null : 1,
      maxLength: 1000,
      decoration: InputDecoration(
        hintText: hint,
        counterText: '',
        hintStyle: SiniearTypography.formRegular.copyWith(
          color: compact ? SiniearColors.text : SiniearColors.navInactive,
        ),
        contentPadding: EdgeInsets.fromLTRB(
          16,
          15,
          16,
          multiline ? (compact ? 33 : 7) : 15,
        ),
        constraints: BoxConstraints(
          minHeight: multiline ? (compact ? 96 : 120) : 56,
        ),
      ),
    ),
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

Future<void> showMeetingCommentComposer(
  BuildContext context,
  MeetingController controller,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: SiniearColors.background,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
  ),
  builder: (_) => _NewCommentSheet(controller: controller),
);

class _NewCommentSheet extends StatefulWidget {
  const _NewCommentSheet({required this.controller});
  final MeetingController controller;
  @override
  State<_NewCommentSheet> createState() => _NewCommentSheetState();
}

class _NewCommentSheetState extends State<_NewCommentSheet> {
  final input = TextEditingController();
  MeetingController get controller => widget.controller;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext sheetContext) => ListenableBuilder(
    listenable: controller,
    builder: (_, _) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          24,
          24,
          24 + MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 272),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('댓글 작성', style: SiniearTypography.formMedium),
              const SizedBox(height: 16),
              const Text(
                '모임에 대한 이야기를 남겨주세요',
                style: SiniearTypography.formRegular,
              ),
              const SizedBox(height: 16),
              _CommentInput(
                key: const ValueKey('comment-input'),
                controller: input,
                hint: '댓글을 입력하세요',
                multiline: true,
                compact: true,
                enabled: !controller.commentBusy,
              ),
              const SizedBox(height: 16),
              if (controller.commentError != null)
                Text(
                  controller.commentError!,
                  style: SiniearTypography.formRegular.copyWith(
                    color: SiniearColors.danger,
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: controller.commentBusy
                          ? null
                          : () => Navigator.pop(sheetContext),
                      style: TextButton.styleFrom(
                        foregroundColor: SiniearColors.text,
                        textStyle: SiniearTypography.formMedium,
                        minimumSize: const Size(0, 56),
                      ),
                      child: const Text('취소'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: SiniearButton(
                      label: '등록',
                      formTypography: true,
                      onPressed: controller.commentBusy
                          ? null
                          : () async {
                              final ok = await controller.saveComment(
                                input.text,
                              );
                              if (sheetContext.mounted && ok) {
                                Navigator.pop(sheetContext);
                              }
                            },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> showMeetingCommentEdit(
  BuildContext context,
  MeetingController controller,
  MeetingComment comment,
) => showDialog<void>(
  context: context,
  builder: (_) => _EditCommentDialog(controller: controller, comment: comment),
);
Future<void> showMeetingCommentDelete(
  BuildContext context,
  MeetingController controller,
  MeetingComment comment,
) => showDialog<void>(
  context: context,
  builder: (_) =>
      _DeleteCommentDialog(controller: controller, comment: comment),
);
