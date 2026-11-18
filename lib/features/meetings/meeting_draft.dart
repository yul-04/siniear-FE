import '../explore/explore_data.dart';
import 'package:flutter/widgets.dart';

/// Wall-clock fields in Korean standard time; API conversion belongs in its adapter.
DateTime koreaNow() {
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

String meetingDateLabel(DateTime date) {
  const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
  return '${date.month}월 ${date.day}일 (${weekdays[date.weekday - 1]})';
}

String meetingTimeLabel(DateTime date) =>
    '${date.hour < 12 ? '오전' : '오후'} ${date.hour % 12 == 0 ? 12 : date.hour % 12}시${date.minute == 0 ? '' : ' ${date.minute}분'}';

class MeetingDraft {
  const MeetingDraft({
    this.title = '',
    this.interest,
    this.startAt,
    this.endAt,
    this.deadlineAt,
    this.location = '',
    this.capacity,
    this.description = '',
    this.district = '동작구',
    this.clubId,
  });
  final String title;
  final MeetingInterest? interest;
  final DateTime? startAt;
  final DateTime? endAt;
  final DateTime? deadlineAt;
  final String location;
  final int? capacity;
  final String description;
  final String district;
  final String? clubId;

  Map<String, String> validate(DateTime now, {bool apiContract = false}) {
    final errors = <String, String>{};
    if (title.trim().isEmpty) errors['title'] = '모임 이름을 입력해 주세요.';
    if (!apiContract && (interest == null || interest == MeetingInterest.all)) {
      errors['interest'] = '관심사를 선택해 주세요.';
    }
    if (startAt == null) {
      errors['start'] = '시작 날짜와 시간을 선택해 주세요.';
    } else if (!startAt!.isAfter(now)) {
      errors['start'] = '시작은 현재 시각 이후로 설정해 주세요.';
    }
    if (endAt == null) {
      errors['end'] = '종료 날짜와 시간을 선택해 주세요.';
    } else if (startAt != null && !endAt!.isAfter(startAt!)) {
      errors['end'] = '종료는 시작 이후로 설정해 주세요.';
    }
    if (deadlineAt == null) {
      errors['deadline'] = '신청 마감 날짜와 시간을 선택해 주세요.';
    } else if (!apiContract && !deadlineAt!.isAfter(now)) {
      errors['deadline'] = '신청 마감은 현재 시각 이후로 설정해 주세요.';
    } else if (startAt != null && deadlineAt!.isAfter(startAt!)) {
      errors['deadline'] = '신청 마감은 시작 시각을 넘길 수 없어요.';
    }
    if (location.trim().isEmpty) errors['location'] = '모임 장소를 입력해 주세요.';
    if (capacity == null || capacity! < 1) {
      errors['capacity'] = '모집 인원은 1명 이상 선택해 주세요.';
    }
    if (!apiContract && description.trim().isEmpty) {
      errors['description'] = '모임 소개를 입력해 주세요.';
    } else if (description.characters.length > 5000) {
      errors['description'] = '모임 소개는 최대 5,000자까지 입력할 수 있어요.';
    }
    if (apiContract) {
      if (title.trim().runes.length > 100) {
        errors['title'] = '모임 이름은 최대 100자까지 입력할 수 있어요.';
      }
      if (location.trim().runes.length > 500) {
        errors['location'] = '모임 장소는 최대 500자까지 입력할 수 있어요.';
      }
      if (description.trim().runes.length > 5000) {
        errors['description'] = '모임 소개는 최대 5,000자까지 입력할 수 있어요.';
      }
    }
    return errors;
  }
}
