import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import 'call_schedules_page.dart';
import 'calls_data.dart';
import 'calls_controller.dart';
import 'call_schedule_form_page.dart';
import 'call_detail_page.dart';

class CallsPage extends StatefulWidget {
  const CallsPage({super.key, this.data, this.demoBanner = false});
  final CallsData? data;
  final bool demoBanner;

  @override
  State<CallsPage> createState() => _CallsPageState();
}

class _CallsPageState extends State<CallsPage> {
  CallsController? _controller;
  CallsController get _data => _controller!;
  bool _ownsData = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final shared = widget.data == null ? CallsScope.maybeOf(context) : null;
    _ownsData = shared == null;
    _controller = shared ?? CallsController(data: widget.data);
  }

  CallStatus? _filter;

  @override
  void dispose() {
    if (_ownsData) _data.dispose();
    super.dispose();
  }

  void _upcoming(String title) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$title 화면을 준비하고 있어요.')));

  void _openSchedules() => Navigator.of(context).push<void>(
    MaterialPageRoute(
      settings: const RouteSettings(name: '/calls/schedules'),
      builder: (_) => CallSchedulesPage(
        data: _data,
        onToggle: (id, enabled) => _toggle(id, enabled),
      ),
    ),
  );

  void _toggle(String id, bool enabled) {
    try {
      _data.toggle(id, enabled);
    } on StateError catch (error) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message.toString())));
    }
  }

  void _addSchedule() => Navigator.push<void>(
    context,
    MaterialPageRoute(
      settings: const RouteSettings(name: '/calls/schedules/create'),
      builder: (_) => CallScheduleFormPage(controller: _data),
    ),
  );
  void _openRecord(CallRecord record) => Navigator.push<void>(
    context,
    MaterialPageRoute(
      settings: RouteSettings(name: '/calls/records/${record.id}'),
      builder: (_) => CallDetailPage(record: record),
    ),
  );

  void _onDestination(SiniearDestination destination) {
    final navigator = Navigator.of(context);
    switch (destination) {
      case SiniearDestination.home:
        navigator.popUntil((route) => route.isFirst);
      case SiniearDestination.explore:
        var found = false;
        navigator.popUntil((route) {
          found =
              route.settings.name == '/explore' ||
              route.settings.name == '/clubs';
          return found || route.isFirst;
        });
        if (!found) navigator.pushNamed('/explore');
      case SiniearDestination.calls:
        break;
      case SiniearDestination.meetings:
        _upcoming('내 모임');
    }
  }

  Future<void> _chooseFilter() async {
    // The record wrapper distinguishes selecting "all" from dismissing the sheet.
    final result = await showModalBottomSheet<({CallStatus? status})>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: SiniearColors.background,
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('통화 상태 선택', style: SiniearTypography.formMedium),
              const SizedBox(height: 16),
              for (final status in <CallStatus?>[
                null,
                ...CallStatus.values,
              ]) ...[
                SiniearChoiceButton(
                  label: status?.label ?? '전체 상태',
                  selected: status == _filter,
                  textStyle: SiniearTypography.formRegular,
                  onPressed: () => Navigator.pop(context, (status: status)),
                ),
                const SizedBox(height: 8),
              ],
              SiniearButton(
                label: '닫기',
                variant: SiniearButtonVariant.secondary,
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && result != null) setState(() => _filter = result.status);
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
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
            child: ValueListenableBuilder<CallsData>(
              valueListenable: _data,
              builder: (context, data, _) {
                final records = data.records
                    .where(
                      (record) => _filter == null || record.status == _filter,
                    )
                    .toList();
                return ListView(
                  key: const PageStorageKey('calls-list'),
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                  children: [
                    if (widget.demoBanner)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 16),
                        child: Text('안부전화는 예시 화면이에요. 실제 예약·발신은 아직 연결되지 않았어요.'),
                      ),
                    SiniearPageHeader(
                      contextLabel: '작은 안부가 큰 힘이 돼요',
                      title: '안부전화',
                      onSettings: () => _upcoming('설정'),
                    ),
                    const SizedBox(height: 16),
                    _NextCallCard(
                      schedule: data.nextSchedule,
                      onManage: _openSchedules,
                    ),
                    const SizedBox(height: 16),
                    _CallTabs(onSchedules: _openSchedules),
                    const SizedBox(height: 16),
                    _HistoryHeading(
                      label: _filter?.label ?? '전체 상태',
                      onFilter: _chooseFilter,
                    ),
                    const SizedBox(height: 16),
                    if (records.isEmpty)
                      _EmptyHistory(
                        filtered: _filter != null,
                        onReset: () => setState(() => _filter = null),
                      )
                    else
                      for (var index = 0; index < records.length; index++) ...[
                        if (index > 0) const SizedBox(height: 16),
                        SiniearCallHistoryCard(
                          key: ValueKey(records[index].id),
                          date: records[index].date,
                          state: records[index].stateLabel,
                          summary: records[index].summaryLabel,
                          hasSummary:
                              records[index].summaryStatus ==
                              CallSummaryStatus.completed,
                          onTap: () => _openRecord(records[index]),
                        ),
                      ],
                    const SizedBox(height: 16),
                    SiniearButton(
                      label: '＋ 전화 일정 추가',
                      formTypography: true,
                      variant: SiniearButtonVariant.secondary,
                      onPressed: _addSchedule,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
      bottomNavigationBar: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SiniearBottomNavigation(
            selectedDestination: SiniearDestination.calls,
            onDestinationSelected: _onDestination,
          ),
        ),
      ),
    ),
  );
}

class _NextCallCard extends StatelessWidget {
  const _NextCallCard({required this.schedule, required this.onManage});
  final CallSchedule? schedule;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 232),
    padding: const EdgeInsets.all(16),
    decoration: const BoxDecoration(
      color: SiniearColors.tint,
      borderRadius: SiniearRadii.control,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            const title = Text(
              '다음에 받을 안부전화',
              style: SiniearTypography.formRegular,
            );
            final state = Text(
              schedule == null ? '일정 꺼짐' : '일정 켜짐',
              style: SiniearTypography.formRegular,
            );
            if (constraints.maxWidth < 300 ||
                MediaQuery.textScalerOf(context).scale(16) > 20) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [title, const SizedBox(height: 8), state],
              );
            }
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [title, state],
            );
          },
        ),
        const SizedBox(height: 8),
        Text(
          schedule == null
              ? '예정된 안부전화가 없어요.'
              : '${schedule!.nextDate}\n${schedule!.time}',
          style: SiniearTypography.formMedium,
        ),
        const SizedBox(height: 8),
        Text(
          schedule == null
              ? '전화 일정을 등록하거나 꺼진 일정을 켜보세요.'
              : '${schedule!.repeat} · 한국 시간',
          style: SiniearTypography.formRegular,
        ),
        const SizedBox(height: 8),
        SiniearButton(
          label: '전화 일정 관리',
          formTypography: true,
          variant: SiniearButtonVariant.secondary,
          onPressed: onManage,
        ),
      ],
    ),
  );
}

class _CallTabs extends StatelessWidget {
  const _CallTabs({required this.onSchedules});
  final VoidCallback onSchedules;

  @override
  Widget build(BuildContext context) {
    final history = SiniearChoiceButton(
      label: '통화 기록',
      selected: true,
      formTypography: true,
      onPressed: () {},
    );
    final schedules = SiniearChoiceButton(
      label: '반복 일정',
      selected: false,
      formTypography: true,
      onPressed: onSchedules,
    );
    if (MediaQuery.textScalerOf(context).scale(24) > 32) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [history, const SizedBox(height: 16), schedules],
      );
    }
    return Row(
      children: [
        Expanded(child: history),
        const SizedBox(width: 16),
        Expanded(child: schedules),
      ],
    );
  }
}

class _HistoryHeading extends StatelessWidget {
  const _HistoryHeading({required this.label, required this.onFilter});
  final String label;
  final VoidCallback onFilter;

  @override
  Widget build(BuildContext context) {
    const title = Text('최근 통화 기록', style: SiniearTypography.formMedium);
    final filter = Tooltip(
      message: '통화 상태 필터',
      child: TextButton(
        onPressed: onFilter,
        style: TextButton.styleFrom(
          foregroundColor: SiniearColors.text,
          textStyle: SiniearTypography.formRegular,
          padding: EdgeInsets.zero,
          minimumSize: const Size(80, 48),
          alignment: Alignment.centerRight,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_drop_down, size: 12),
          ],
        ),
      ),
    );
    if (MediaQuery.sizeOf(context).width < 368 ||
        MediaQuery.textScalerOf(context).scale(16) > 20) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title,
          Align(alignment: Alignment.centerRight, child: filter),
        ],
      );
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const Padding(padding: EdgeInsets.only(right: 112), child: title),
        Positioned(right: 0, top: -8, bottom: -8, child: filter),
      ],
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory({required this.filtered, required this.onReset});
  final bool filtered;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: const BoxDecoration(
      color: SiniearColors.soft,
      borderRadius: SiniearRadii.control,
    ),
    child: Column(
      children: [
        Text(
          filtered ? '해당 상태의 통화 기록이 없어요.' : '아직 통화 기록이 없어요.',
          style: SiniearTypography.formMedium,
          textAlign: TextAlign.center,
        ),
        if (filtered) ...[
          const SizedBox(height: 16),
          SiniearButton(
            label: '전체 기록 보기',
            variant: SiniearButtonVariant.secondary,
            onPressed: onReset,
          ),
        ],
      ],
    ),
  );
}
