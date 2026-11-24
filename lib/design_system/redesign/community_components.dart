import 'package:flutter/material.dart';
import '../tokens.dart';
import 'icons.dart';
import 'profile_components.dart';

class SiniearNextMeetingCard extends StatelessWidget {
  const SiniearNextMeetingCard({
    super.key,
    required this.category,
    required this.title,
    required this.when,
    required this.location,
    this.onTap,
  });
  final String category;
  final String title;
  final String when;
  final String location;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => SiniearSurface(
    onTap: onTap,
    minHeight: 176,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(category, style: SiniearTypography.formRegular),
        const SizedBox(height: 8),
        Text(title, style: SiniearTypography.formMedium),
        const SizedBox(height: 8),
        Text(when, style: SiniearTypography.formRegular),
        const SizedBox(height: 8),
        Text(location, style: SiniearTypography.formRegular),
      ],
    ),
  );
}

class SiniearCommentEntry extends StatelessWidget {
  const SiniearCommentEntry({
    super.key,
    required this.initial,
    required this.onTap,
  });
  final String initial;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      SiniearProfileAvatar(size: 48, initial: initial),
      const SizedBox(width: 8),
      Expanded(
        child: Material(
          color: SiniearColors.soft,
          borderRadius: BorderRadius.circular(24),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(24),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                '댓글 추가…',
                style: SiniearTypography.formRegular.copyWith(
                  color: SiniearColors.navInactive,
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class SiniearReplyToggle extends StatelessWidget {
  const SiniearReplyToggle({
    super.key,
    required this.count,
    required this.expanded,
    required this.onPressed,
  });
  final int count;
  final bool expanded;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => Semantics(
    expanded: expanded,
    child: TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: SiniearColors.tint,
        foregroundColor: SiniearColors.text,
        textStyle: SiniearTypography.formRegular,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SiniearRedesignSvg(
            expanded
                ? SiniearRedesignIcon.repliesUp
                : SiniearRedesignIcon.repliesDown,
          ),
          const SizedBox(width: 8),
          Flexible(child: Text(expanded ? '답글 숨기기' : '답글 $count개')),
        ],
      ),
    ),
  );
}

enum SiniearCommentAction { edit, delete }

class SiniearCommentItem extends StatefulWidget {
  const SiniearCommentItem({
    super.key,
    required this.initial,
    required this.author,
    required this.content,
    required this.time,
    required this.onReply,
    this.replyCount = 0,
    this.repliesExpanded = false,
    this.onToggleReplies,
    this.replies = const [],
    this.isReply = false,
    this.onAction,
  });
  final String initial;
  final String author;
  final String content;
  final String time;
  final VoidCallback onReply;
  final int replyCount;
  final bool repliesExpanded;
  final VoidCallback? onToggleReplies;
  final List<Widget> replies;
  final bool isReply;

  /// Supply only when the authenticated user has edit/delete permission.
  final ValueChanged<SiniearCommentAction>? onAction;
  @override
  State<SiniearCommentItem> createState() => _SiniearCommentItemState();
}

class _SiniearCommentItemState extends State<SiniearCommentItem> {
  bool _menuOpen = false;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SiniearProfileAvatar(
            size: widget.isReply ? 32 : 48,
            initial: widget.initial,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        widget.author,
                        style: SiniearTypography.formRegular,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (widget.onAction == null)
                      Flexible(
                        child: Text(
                          widget.time,
                          textAlign: TextAlign.end,
                          style: SiniearTypography.formRegular.copyWith(
                            color: SiniearColors.navInactive,
                          ),
                        ),
                      )
                    else
                      IconButton(
                        tooltip: '댓글 메뉴',
                        padding: EdgeInsets.zero,
                        icon: const SiniearRedesignSvg(
                          SiniearRedesignIcon.commentMenu,
                        ),
                        onPressed: () => setState(() => _menuOpen = !_menuOpen),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(widget.content, style: SiniearTypography.formRegular),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton(
                      onPressed: widget.onReply,
                      style: TextButton.styleFrom(
                        foregroundColor: SiniearColors.text,
                        textStyle: SiniearTypography.formRegular,
                        minimumSize: const Size(96, 48),
                      ),
                      child: const Text('답글 달기'),
                    ),
                    if (widget.replyCount > 0 && widget.onToggleReplies != null)
                      SiniearReplyToggle(
                        count: widget.replyCount,
                        expanded: widget.repliesExpanded,
                        onPressed: widget.onToggleReplies!,
                      ),
                  ],
                ),
                if (_menuOpen && widget.onAction != null)
                  SiniearCommentMenu(
                    onEdit: () => _action(SiniearCommentAction.edit),
                    onDelete: () => _action(SiniearCommentAction.delete),
                    onClose: () => setState(() => _menuOpen = false),
                  ),
              ],
            ),
          ),
        ],
      ),
      if (widget.repliesExpanded)
        Padding(
          padding: const EdgeInsets.only(left: 56, top: 16),
          child: Column(
            children: [
              for (final reply in widget.replies) ...[
                reply,
                const SizedBox(height: 16),
              ],
            ],
          ),
        ),
    ],
  );

  void _action(SiniearCommentAction action) {
    setState(() => _menuOpen = false);
    widget.onAction?.call(action);
  }
}

class SiniearCommentMenu extends StatelessWidget {
  const SiniearCommentMenu({
    super.key,
    required this.onEdit,
    required this.onDelete,
    required this.onClose,
  });
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(8),
    decoration: const BoxDecoration(
      color: SiniearColors.soft,
      borderRadius: BorderRadius.all(Radius.circular(16)),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(child: _action('수정', onEdit)),
            const SizedBox(width: 8),
            Expanded(child: _action('삭제', onDelete)),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(width: double.infinity, child: _action('닫기', onClose)),
      ],
    ),
  );
  Widget _action(String label, VoidCallback callback) => TextButton(
    onPressed: callback,
    style: TextButton.styleFrom(
      backgroundColor: SiniearColors.background,
      foregroundColor: SiniearColors.text,
      textStyle: SiniearTypography.formRegular,
      minimumSize: const Size(0, 48),
      shape: const RoundedRectangleBorder(borderRadius: SiniearRadii.field),
    ),
    child: Text(label),
  );
}
