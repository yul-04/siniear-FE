import 'package:flutter/widgets.dart';
import 'calls_data.dart';

const callWeekdays = ['월', '화', '수', '목', '금', '토', '일'];
DateTime callsNow() {
  final value = DateTime.now().toUtc().add(const Duration(hours: 9));
  return DateTime(
    value.year,
    value.month,
    value.day,
    value.hour,
    value.minute,
    value.second,
  );
}

class CallScheduleDraft {
  const CallScheduleDraft({
    required this.weekdays,
    required this.hour,
    required this.minute,
    required this.consented,
    required this.enabled,
  });
  final Set<int> weekdays;
  final int hour;
  final int minute;
  final bool consented;
  final bool enabled;
  String? validate(CallsData data) {
    if (weekdays.isEmpty || weekdays.any((day) => day < 1 || day > 7)) {
      return '반복 요일을 하나 이상 선택해 주세요.';
    }
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      return '올바른 전화 받을 시간을 선택해 주세요.';
    }
    if (!data.phoneVerified || data.maskedPhone.isEmpty) {
      return '회원정보에서 전화번호를 확인해 주세요.';
    }
    if (!consented) return '안부전화 수신에 동의해 주세요.';
    return null;
  }

  DateTime nextAt(DateTime now) {
    for (var offset = 0; offset <= 7; offset++) {
      final candidate = DateTime(
        now.year,
        now.month,
        now.day + offset,
        hour,
        minute,
      );
      if (weekdays.contains(candidate.weekday) && candidate.isAfter(now)) {
        return candidate;
      }
    }
    throw StateError('반복 요일을 선택해 주세요.');
  }
}

/// Local demo state. API integration must enforce consent and phone verification.
class CallsController extends ValueNotifier<CallsData> {
  CallsController({CallsData? data, DateTime Function()? now})
    : _now = now ?? callsNow,
      super(data ?? CallsData.sample);
  final DateTime Function() _now;
  int _sequence = 0;
  void _replace(List<CallSchedule> schedules) => value = CallsData(
    schedules: List.unmodifiable(schedules),
    records: value.records,
    maskedPhone: value.maskedPhone,
    phoneVerified: value.phoneVerified,
  );
  Future<void> save(CallScheduleDraft draft, {String? id}) async {
    final error = draft.validate(value);
    if (error != null) throw StateError(error);
    if (id != null && !value.schedules.any((schedule) => schedule.id == id)) {
      throw StateError('삭제된 일정이에요. 목록으로 돌아가 주세요.');
    }
    var savedId = id;
    if (savedId == null) {
      do {
        savedId = 'call-${++_sequence}';
      } while (value.schedules.any((schedule) => schedule.id == savedId));
    }
    final days = draft.weekdays.toList()..sort();
    final next = draft.nextAt(_now());
    final periodHour = draft.hour % 12 == 0 ? 12 : draft.hour % 12;
    final time =
        '${draft.hour < 12 ? '오전' : '오후'} $periodHour시${draft.minute == 0 ? '' : ' ${draft.minute}분'}';
    final schedule = CallSchedule(
      id: savedId,
      repeat: '매주 ${days.map((day) => callWeekdays[day - 1]).join('·')}',
      time: time,
      nextDate:
          '${next.month}월 ${next.day}일 (${callWeekdays[next.weekday - 1]})',
      nextAt: next,
      enabled: draft.enabled,
      weekdays: List.unmodifiable(days),
      hour: draft.hour,
      minute: draft.minute,
      consented: draft.consented,
    );
    _replace(
      id == null
          ? [...value.schedules, schedule]
          : [
              for (final entry in value.schedules)
                entry.id == id ? schedule : entry,
            ],
    );
  }

  void toggle(String id, bool enabled) {
    final schedule = value.schedules.where((entry) => entry.id == id);
    if (schedule.isEmpty) return;
    if (enabled && (!value.phoneVerified || !schedule.first.consented)) {
      throw StateError('전화번호 확인과 수신 동의가 필요해요.');
    }
    value = value.setEnabled(id, enabled);
  }

  Future<void> delete(String id) async => _replace([
    for (final schedule in value.schedules)
      if (schedule.id != id) schedule,
  ]);
}

class CallsScope extends InheritedWidget {
  const CallsScope({super.key, required this.controller, required super.child});
  final CallsController controller;
  static CallsController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CallsScope>()?.controller;
  @override
  bool updateShouldNotify(CallsScope oldWidget) =>
      controller != oldWidget.controller;
}
