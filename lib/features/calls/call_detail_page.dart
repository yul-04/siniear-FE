import 'package:flutter/material.dart';
import '../../design_system/design_system.dart';
import 'call_page_parts.dart';
import 'calls_data.dart';

class CallDetailPage extends StatelessWidget {
  const CallDetailPage({super.key, required this.record});
  final CallRecord record;
  bool get _hasSummary => record.summary?.trim().isNotEmpty == true;
  String get _summary => switch (record.summaryStatus) {
    CallSummaryStatus.completed =>
      _hasSummary ? record.summary! : '통화 요약을 불러오지 못했어요.\n통화 기록은 그대로 남아 있어요.',
    CallSummaryStatus.processing => '통화 요약을 정리하고 있어요.\n완료되면 이곳에서 확인할 수 있어요.',
    CallSummaryStatus.failed => '통화 요약을 만들지 못했어요.\n통화 기록은 그대로 남아 있어요.',
    CallSummaryStatus.none => '연결되지 않은 통화에는\n요약이 제공되지 않아요.',
  };
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            children: [
              CallPageHeader(
                backLabel: '통화 기록으로 돌아가기',
                title: '통화 상세',
                onBack: () => Navigator.maybePop(context),
              ),
              const SizedBox(height: 24),
              Container(
                constraints: const BoxConstraints(minHeight: 160),
                padding: const EdgeInsets.all(17),
                decoration: BoxDecoration(
                  border: Border.all(color: SiniearColors.border),
                  borderRadius: SiniearRadii.control,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.status.label,
                      style: SiniearTypography.formMedium,
                    ),
                    const SizedBox(height: 16),
                    Text(record.date, style: SiniearTypography.formRegular),
                    const SizedBox(height: 16),
                    Text(
                      record.durationMinutes == null
                          ? (record.status == CallStatus.completed
                                ? '통화 시간 · 정보 없음'
                                : '통화 시간 · 연결되지 않음')
                          : '통화 시간 · ${record.durationMinutes}분',
                      style: SiniearTypography.formRegular,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text('통화 요약', style: SiniearTypography.formMedium),
              const SizedBox(height: 16),
              Container(
                constraints: const BoxConstraints(minHeight: 80),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color:
                      record.summaryStatus == CallSummaryStatus.completed &&
                          _hasSummary
                      ? SiniearColors.tint
                      : SiniearColors.soft,
                  borderRadius: SiniearRadii.control,
                ),
                child: Text(_summary, style: SiniearTypography.formRegular),
              ),
              const SizedBox(height: 24),
              const Text(
                '통화가 끝난 뒤 요약이 준비돼요.\n요약이 없어도 통화 상태는 확인할 수 있어요.',
                style: SiniearTypography.formRegular,
              ),
            ],
          ),
        ),
      ),
    ),
    bottomNavigationBar: CallPageFooter(
      label: '통화 기록으로 돌아가기',
      secondary: true,
      onPressed: () => Navigator.maybePop(context),
    ),
  );
}
