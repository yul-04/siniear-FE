import 'dart:math';
import 'package:flutter/foundation.dart';
import '../features/explore/club_meetings_data.dart';
import '../features/meetings/meeting_data.dart';
import '../features/meetings/meeting_draft.dart';
import '../features/meetings/meeting_repository.dart';
import 'api_client.dart';

DateTime apiKoreaTime(String value) {
  if (!RegExp(r'(Z|[+-]\d{2}:\d{2})$').hasMatch(value)) {
    throw const FormatException('Timezone required');
  }
  final utc = DateTime.parse(value).toUtc().add(const Duration(hours: 9));
  return DateTime(
    utc.year,
    utc.month,
    utc.day,
    utc.hour,
    utc.minute,
    utc.second,
  );
}

String apiTimestamp(DateTime wallClock) =>
    '${DateTime(wallClock.year, wallClock.month, wallClock.day, wallClock.hour, wallClock.minute, wallClock.second).toIso8601String()}+09:00';
String _requestKey() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

class ApiMeetingRepository extends ChangeNotifier implements MeetingRepository {
  ApiMeetingRepository(this.api);
  final ApiClient api;
  final Map<String, MeetingSnapshot> _cache = {};
  @override
  List<MeetingSnapshot> get registrationHistory => _cache.values
      .where((row) => _registrations.containsKey(row.meeting.id))
      .toList();
  final Map<String, Map<String, dynamic>> _registrations = {};
  final Map<String, String> _pendingKeys = {};
  final Set<String> _createdIds = {};
  List<Map<String, dynamic>> groups = [];
  List<MeetingDetail> meetings = [];
  List<MeetingDetail> recommendations = [];
  Future<void>? _refreshing;
  bool _disposed = false;
  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  bool get isRemote => true;
  @override
  bool get supportsComments => false;
  @override
  String get currentUserId => api.config.seniorId;
  String regionLabel(String code) =>
      code == api.config.regionCode ? api.config.regionLabel : '지역 $code';
  Map<String, dynamic>? group(String? id) {
    for (final value in groups) {
      if (value['id'] == id) return value;
    }
    return null;
  }

  ClubMeetingsData get ownedClubs => ClubMeetingsData(
    memberships: [
      for (final value in groups)
        if (value['owner_id'] == currentUserId && value['status'] == 'active')
          ClubMembership(
            id: value['id'] as String,
            name: value['name'] as String,
            filterLabel: value['name'] as String,
            role: ClubRole.leader,
            interest: (value['interests'] as List).join(' · '),
            region: regionLabel(value['region_code'] as String),
            description: value['description'] as String,
          ),
    ],
    meetings: const [],
  );
  @override
  List<MeetingSnapshot> get createdMeetings => [
    for (final id in _createdIds)
      if (_cache[id] != null) _cache[id]!,
  ];
  MeetingDetail decodeMeeting(Map<String, dynamic> data) {
    final start = apiKoreaTime(data['starts_at'] as String);
    final end = apiKoreaTime(data['ends_at'] as String);
    final deadline = apiKoreaTime(data['registration_closes_at'] as String);
    final club = group(data['group_id'] as String?);
    final status = data['status'] as String;
    final label = switch (status) {
      'recruiting' => '모집 중',
      'closed' => '모집 마감',
      'canceled' => '취소됨',
      'completed' => '종료됨',
      _ => '상태 확인 필요',
    };
    return MeetingDetail(
      id: data['id'] as String,
      title: data['title'] as String,
      category:
          '${club?['name'] ?? (data['group_id'] == null ? '번개모임' : '동호회 일정')} · $label',
      when: '${meetingDateLabel(start)} ${meetingTimeLabel(start)}',
      location: data['location'] as String,
      participants: data['participant_count'] as int,
      capacity: data['capacity'] as int,
      description: data['description'] as String,
      summary: data['description'] as String,
      organizer: data['owner_id'] == currentUserId ? '내가 개설한 모임' : '모임 개설자',
      organizerInfo: data['group_id'] == null ? '번개모임 개설자' : '동호회 모임장',
      isStarted: !start.isAfter(koreaNow()),
      startAt: start,
      endAt: end,
      deadlineAt: deadline,
      district: regionLabel(data['region_code'] as String),
      clubId: data['group_id'] as String?,
      clubName: club?['name'] as String?,
      status: status,
      ownerId: data['owner_id'] as String,
    );
  }

  MeetingSnapshot _save(MeetingDetail meeting) {
    final registration = _registrations[meeting.id];
    final snapshot = MeetingSnapshot(
      meeting: meeting,
      participants: meeting.participants,
      registration: registration == null
          ? MeetingRegistration.notRegistered
          : registration['status'] == 'confirmed'
          ? MeetingRegistration.confirmed
          : MeetingRegistration.canceled,
    );
    _cache[meeting.id] = snapshot;
    return snapshot;
  }

  void _setRegistrations(List<Map<String, dynamic>> rows) {
    _registrations.clear();
    for (final row in rows) {
      _registrations[row['meeting_id'] as String] = row;
    }
  }

  Future<void> refresh() {
    return _refreshing ??= _refreshIndex().whenComplete(
      () => _refreshing = null,
    );
  }

  Future<void> _refreshIndex() async {
    final rows = await Future.wait([
      api.all('groups'),
      api.all('meetings'),
      api.all('seniors/$currentUserId/registrations'),
    ]);
    groups = rows[0];
    _setRegistrations(rows[2]);
    meetings = rows[1].map(decodeMeeting).toList();
    for (final meeting in meetings) {
      _save(meeting);
    }
    _changed();
  }

  Future<void> refreshHome() async {
    await refresh();
    final payload = await api.request(
      'GET',
      'seniors/$currentUserId/meeting-recommendations',
      query: {'limit': '10'},
    );
    recommendations = (payload['items'] as List)
        .map((row) => decodeMeeting(Map<String, dynamic>.from(row as Map)))
        .toList();
    for (final meeting in recommendations) {
      _save(meeting);
    }
    _changed();
  }

  List<MeetingDetail> get myMeetings => [
    for (final row in _registrations.values)
      if (row['status'] == 'confirmed' && _cache[row['meeting_id']] != null)
        _cache[row['meeting_id']]!.meeting,
  ];
  @override
  MeetingSnapshot read(MeetingDetail meeting) =>
      _cache[meeting.id] ??
      MeetingSnapshot(meeting: meeting, participants: meeting.participants);
  @override
  Future<MeetingSnapshot> load(MeetingDetail meeting) async {
    final rows = await Future.wait<dynamic>([
      api.request('GET', 'meetings/${meeting.id}'),
      api.all('seniors/$currentUserId/registrations'),
    ]);
    _setRegistrations(rows[1] as List<Map<String, dynamic>>);
    final result = _save(
      decodeMeeting(Map<String, dynamic>.from(rows[0] as Map)),
    );
    final index = meetings.indexWhere((entry) => entry.id == meeting.id);
    if (index >= 0) meetings[index] = result.meeting;
    _changed();
    return result;
  }

  @override
  Future<MeetingSnapshot> create(MeetingDraft draft) async {
    final errors = draft.validate(koreaNow(), apiContract: true);
    if (errors.isNotEmpty) throw MeetingRequestException(errors.values.first);
    final body = <String, dynamic>{
      'title': draft.title.trim(),
      'description': draft.description.trim(),
      'starts_at': apiTimestamp(draft.startAt!),
      'ends_at': apiTimestamp(draft.endAt!),
      'registration_closes_at': apiTimestamp(draft.deadlineAt!),
      'location': draft.location.trim(),
      'capacity': draft.capacity,
    };
    String path = 'meetings';
    if (draft.clubId != null) {
      final club = group(draft.clubId);
      if (club == null ||
          club['owner_id'] != currentUserId ||
          club['status'] != 'active') {
        throw const MeetingRequestException('운영 중인 동호회의 모임장만 게시할 수 있어요.');
      }
      path = 'groups/${draft.clubId}/meetings';
    } else {
      if (draft.district != api.config.regionLabel) {
        throw const MeetingRequestException('모임 지역을 다시 확인해 주세요.');
      }
      body['region_code'] = api.config.regionCode;
    }
    final response = await api.request('POST', path, body: body);
    MeetingSnapshot result;
    try {
      result = _save(decodeMeeting(Map<String, dynamic>.from(response as Map)));
    } catch (_) {
      throw const ApiException(
        '게시 결과를 확인하지 못했어요. 목록을 새로고침해 주세요.',
        uncertain: true,
      );
    }
    _createdIds.add(result.meeting.id);
    meetings.add(result.meeting);
    _changed();
    return result;
  }

  @override
  Future<MeetingSnapshot> register(MeetingDetail meeting) async {
    final key = _pendingKeys.putIfAbsent(meeting.id, _requestKey);
    try {
      await api.request(
        'POST',
        'meetings/${meeting.id}/registrations',
        headers: {'Idempotency-Key': key},
      );
    } on ApiException catch (error) {
      if (error.status != null && error.status! >= 400 && error.status! < 500) {
        _pendingKeys.remove(meeting.id);
      }
      rethrow;
    }
    final result = await load(meeting);
    _pendingKeys.remove(meeting.id);
    return result;
  }

  @override
  Future<MeetingSnapshot> cancel(MeetingDetail meeting) async {
    final row = _registrations[meeting.id];
    if (row == null) {
      throw const MeetingRequestException('신청 정보를 새로고침한 뒤 다시 확인해 주세요.');
    }
    await api.request(
      'DELETE',
      'meetings/${meeting.id}/registrations/${row['id']}',
      headers: {'If-Match': '"${row['version']}"'},
    );
    _pendingKeys.remove(meeting.id);
    return load(meeting);
  }

  @override
  Future<MeetingSnapshot> saveComment(
    MeetingDetail meeting,
    String body, {
    String? id,
    String? parentId,
  }) async => throw const MeetingRequestException('일정 댓글 API가 제공되지 않습니다.');
  @override
  Future<MeetingSnapshot> deleteComment(
    MeetingDetail meeting,
    String id,
  ) async => throw const MeetingRequestException('일정 댓글 API가 제공되지 않습니다.');
  @override
  void dispose() {
    _disposed = true;
    api.close();
    super.dispose();
  }
}
