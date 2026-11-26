import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../design_system/design_system.dart';
import '../../design_system/redesign/redesign.dart';
import '../explore/explore_page.dart';
import '../../api/api_meeting_repository.dart';
import '../../api/api_pages.dart';
import 'meeting_data.dart';
import 'meeting_draft.dart';
import 'meeting_repository.dart';
import 'meeting_detail_page.dart';
import 'meeting_navigation.dart';

enum MyMeetingTab { confirmed, past, canceled }

class MyMeetingsPage extends StatefulWidget {
  const MyMeetingsPage({
    super.key,
    required this.repository,
    this.initialTab = MyMeetingTab.confirmed,
    this.initialDate,
    this.today,
  });
  final MeetingRepository repository;
  final MyMeetingTab initialTab;
  final DateTime? initialDate;
  final DateTime? today;
  @override
  State<MyMeetingsPage> createState() => _MyMeetingsPageState();
}

class _MyMeetingsPageState extends State<MyMeetingsPage> {
  late MyMeetingTab _tab = widget.initialTab;
  late final DateTime _today = widget.today ?? koreaNow();
  late DateTime _selectedDate = widget.initialDate ?? _today;
  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
  Future<void> _open(MeetingDetail meeting) async {
    await MeetingDetailPage.open(
      context,
      meeting,
      repository: widget.repository,
    );
    if (mounted) setState(() {});
  }

  Future<void> _find() async {
    final repo = widget.repository;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/explore'),
        builder: (_) => repo is ApiMeetingRepository
            ? ApiExplorePage(repository: repo)
            : MeetingRepositoryScope(
                repository: repo,
                child: const ExplorePage(),
              ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final rows =
        widget.repository.registrationHistory.where((row) {
          if (_tab == MyMeetingTab.canceled) {
            return row.registration == MeetingRegistration.canceled ||
                row.meeting.status == 'canceled';
          }
          if (row.meeting.status == 'canceled') {
            return false;
          }
          final past =
              row.meeting.status == 'completed' ||
              (row.meeting.endAt != null &&
                  !row.meeting.endAt!.isAfter(_today));
          return row.registration == MeetingRegistration.confirmed &&
              (_tab == MyMeetingTab.past ? past : !past);
        }).toList()..sort(
          (a, b) => (a.meeting.startAt ?? _selectedDate).compareTo(
            b.meeting.startAt ?? _selectedDate,
          ),
        );
    final confirmed = _tab == MyMeetingTab.confirmed;
    final dayRows = confirmed
        ? rows
              .where(
                (r) =>
                    r.meeting.startAt == null ||
                    _sameDay(r.meeting.startAt!, _selectedDate),
              )
              .toList()
        : rows;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              children: [
                SiniearPageHeader(
                  contextLabel: '함께하는 즐거운 하루',
                  title: '내 모임 및 일정',
                  onSettings: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('설정 화면을 준비하고 있어요.')),
                  ),
                ),
                const SizedBox(height: 16),
                SiniearButton(
                  label: '모임 찾기',
                  formTypography: true,
                  onPressed: _find,
                ),
                const SizedBox(height: 16),
                SiniearFilterRow(
                  children: [
                    for (final (tab, label) in const [
                      (MyMeetingTab.confirmed, '신청 완료'),
                      (MyMeetingTab.past, '지난 일정'),
                      (MyMeetingTab.canceled, '취소됨'),
                    ])
                      SiniearChoiceButton(
                        label: label,
                        selected: _tab == tab,
                        minWidth: 112,
                        textStyle: SiniearTypography.formRegular,
                        onPressed: () => setState(() => _tab = tab),
                      ),
                  ],
                ),
                if (confirmed) ...[
                  const SizedBox(height: 16),
                  _calendar(),
                  const SizedBox(height: 16),
                  Text(
                    '${_selectedDate.day}일 ${const ['월', '화', '수', '목', '금', '토', '일'][_selectedDate.weekday - 1]}요일${_sameDay(_selectedDate, _today) ? ' · 오늘' : ''}',
                    style: SiniearTypography.medium,
                  ),
                ] else ...[
                  const SizedBox(height: 24),
                  Text(
                    _tab == MyMeetingTab.past ? '지난 모임 일정' : '취소된 참가 신청',
                    style: SiniearTypography.formMedium,
                  ),
                ],
                const SizedBox(height: 16),
                if (!confirmed && dayRows.isEmpty)
                  const Text(
                    '해당하는 모임이 없어요.',
                    style: SiniearTypography.formRegular,
                  ),
                for (final row in dayRows) ...[
                  if (confirmed)
                    SiniearMeetingCard(
                      category: _sameDay(_selectedDate, _today)
                          ? '참가 확정 · 오늘'
                          : '참가 확정',
                      title: row.meeting.title,
                      when: _time(row.meeting),
                      where: '${row.meeting.location} · ${row.participants}명',
                      onTap: () => _open(row.meeting),
                    )
                  else
                    SiniearSurface(
                      color: _tab == MyMeetingTab.canceled
                          ? SiniearColors.soft
                          : SiniearColors.background,
                      bordered: _tab != MyMeetingTab.canceled,
                      minHeight: 176,
                      onTap: () => _open(row.meeting),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _tab == MyMeetingTab.canceled
                                ? (row.meeting.status == 'canceled'
                                      ? '모임 취소됨'
                                      : '신청 취소됨')
                                : '지난 일정',
                            style: SiniearTypography.formRegular,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            row.meeting.title,
                            style: SiniearTypography.formMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            row.meeting.when,
                            style: SiniearTypography.formRegular,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${row.meeting.location}${_tab == MyMeetingTab.canceled ? (row.meeting.status == 'canceled' ? ' · 모임이 취소되었어요' : ' · 참가 신청이 취소되었어요') : ''}',
                            style: SiniearTypography.formRegular,
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                ],
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: MeetingNavigation(
        repository: widget.repository,
        onMeetings: () {},
      ),
    );
  }

  String _time(MeetingDetail meeting) {
    if (meeting.startAt == null) return meeting.when;
    final end = meeting.endAt;
    return '${meetingTimeLabel(meeting.startAt!)}${end == null ? '' : ' ~ ${meetingTimeLabel(end)}'}';
  }

  Widget _calendar() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              '${_selectedDate.year}년 ${_selectedDate.month}월',
              style: SiniearTypography.medium,
            ),
          ),
          for (final (days, label, glyph) in [
            (-7, '이전 주', '‹'),
            (7, '다음 주', '›'),
          ])
            TextButton(
              onPressed: () => setState(
                () => _selectedDate = _selectedDate.add(Duration(days: days)),
              ),
              style: TextButton.styleFrom(
                foregroundColor: SiniearColors.text,
                minimumSize: const Size(32, 32),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Semantics(
                label: label,
                excludeSemantics: true,
                child: Text(glyph, style: SiniearTypography.regular),
              ),
            ),
        ],
      ),
      const SizedBox(height: 16),
      LayoutBuilder(
        builder: (context, constraints) {
          final start = DateTime(
            _selectedDate.year,
            _selectedDate.month,
            _selectedDate.day - (_selectedDate.weekday - 1),
          );
          final cell =
              48 +
              math.max(0, MediaQuery.textScalerOf(context).scale(24) - 24) * 2;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: SizedBox(
                width: math.max(constraints.maxWidth - 16, cell * 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < 7; i++)
                      Expanded(child: _date(start.add(Duration(days: i)))),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ],
  );
  Widget _date(DateTime date) {
    final selected = _sameDay(date, _selectedDate);
    return Semantics(
      selected: selected,
      button: true,
      label: '${date.year}년 ${date.month}월 ${date.day}일',
      child: Material(
        color: selected ? SiniearColors.primary : SiniearColors.background,
        borderRadius: SiniearRadii.control,
        child: InkWell(
          key: ValueKey('meeting-date-${date.year}-${date.month}-${date.day}'),
          borderRadius: SiniearRadii.control,
          onTap: () => setState(() => _selectedDate = date),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 80),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    const ['월', '화', '수', '목', '금', '토', '일'][date.weekday - 1],
                    style: SiniearTypography.regular.copyWith(
                      color: selected
                          ? SiniearColors.onPrimary
                          : SiniearColors.text,
                    ),
                  ),
                  Text(
                    '${date.day}',
                    style: SiniearTypography.medium.copyWith(
                      color: selected
                          ? SiniearColors.onPrimary
                          : SiniearColors.text,
                    ),
                    softWrap: false,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
