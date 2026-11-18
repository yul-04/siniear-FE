enum CallStatus {
  completed('통화 완료'),
  unanswered('미응답'),
  failed('통화 실패');

  const CallStatus(this.label);
  final String label;
}

enum CallSummaryStatus { completed, processing, failed, none }

class CallRecord {
  const CallRecord({
    required this.id,
    required this.date,
    required this.status,
    this.durationMinutes,
    this.summaryStatus = CallSummaryStatus.none,
    this.summary,
  });
  final String id;
  final String date;
  final CallStatus status;
  final int? durationMinutes;
  final CallSummaryStatus summaryStatus;
  final String? summary;

  String get stateLabel => durationMinutes == null
      ? status.label
      : '${status.label} · $durationMinutes분';
  String get summaryLabel => switch (summaryStatus) {
    CallSummaryStatus.completed => '요약 완료 · 자세히 보기',
    CallSummaryStatus.processing => '통화 요약을 준비하고 있어요.',
    CallSummaryStatus.failed => '통화 요약을 불러오지 못했어요.',
    CallSummaryStatus.none =>
      status == CallStatus.unanswered ? '연결되지 않아 통화 요약이 없어요.' : '통화 요약이 없어요.',
  };
}

class CallSchedule {
  const CallSchedule({
    required this.id,
    required this.repeat,
    required this.time,
    required this.nextDate,
    required this.nextAt,
    required this.enabled,
    this.weekdays = const [],
    this.hour = 14,
    this.minute = 0,
    this.consented = true,
  });
  final String id;
  final String repeat;
  final String time;
  final String nextDate;
  final DateTime nextAt;
  final bool enabled;
  final List<int> weekdays;
  final int hour;
  final int minute;
  final bool consented;

  CallSchedule withEnabled(bool value) => CallSchedule(
    id: id,
    repeat: repeat,
    time: time,
    nextDate: nextDate,
    nextAt: nextAt,
    enabled: value,
    weekdays: weekdays,
    hour: hour,
    minute: minute,
    consented: consented,
  );
}

class CallsData {
  const CallsData({
    required this.schedules,
    required this.records,
    this.maskedPhone = '010-****-1234',
    this.phoneVerified = true,
  });
  final List<CallSchedule> schedules;
  final List<CallRecord> records;
  final String maskedPhone;
  final bool phoneVerified;

  CallSchedule? get nextSchedule {
    final active = schedules.where((schedule) => schedule.enabled).toList()
      ..sort((a, b) => a.nextAt.compareTo(b.nextAt));
    return active.isEmpty ? null : active.first;
  }

  CallsData setEnabled(String id, bool enabled) => CallsData(
    schedules: [
      for (final schedule in schedules)
        schedule.id == id ? schedule.withEnabled(enabled) : schedule,
    ],
    records: records,
    maskedPhone: maskedPhone,
    phoneVerified: phoneVerified,
  );

  /// Fixed Figma fixtures. API supplies authoritative nextAt and history later.
  static final sample = CallsData(
    schedules: [
      CallSchedule(
        id: 'tue-thu',
        repeat: '매주 화·목',
        time: '오후 2시',
        nextDate: '11월 17일 (화)',
        nextAt: DateTime(2026, 11, 17, 14),
        enabled: true,
        weekdays: const [2, 4],
      ),
      CallSchedule(
        id: 'sat',
        repeat: '매주 토',
        time: '오전 10시',
        nextDate: '11월 21일 (토)',
        nextAt: DateTime(2026, 11, 21, 10),
        enabled: false,
        weekdays: const [6],
        hour: 10,
      ),
    ],
    records: const [
      CallRecord(
        id: 'completed',
        date: '11월 12일 (목) 오후 2시',
        status: CallStatus.completed,
        durationMinutes: 12,
        summaryStatus: CallSummaryStatus.completed,
        summary: '식사와 가벼운 산책 이야기를 나눴어요.\n편안하게 일상 안부를 나누었어요.',
      ),
      CallRecord(
        id: 'unanswered',
        date: '11월 10일 (화) 오후 2시',
        status: CallStatus.unanswered,
      ),
    ],
  );
}
