import '../../api/api_client.dart';
import '../../api/api_meeting_repository.dart';
import '../auth/activity_region.dart';
import '../meetings/meeting_data.dart';
import '../meetings/meeting_draft.dart' show koreaNow;
import 'club_meetings_data.dart';

class ManagedClub {
  ManagedClub(Map<String, dynamic> values) : values = Map.unmodifiable(values) {
    if (values['id'] is! String ||
        values['name'] is! String ||
        !['active', 'closed'].contains(values['status'])) {
      throw const ApiException('동호회 정보를 다시 확인해 주세요.');
    }
  }
  final Map<String, dynamic> values;
  String get id => values['id'] as String;
  String get name => values['name'] as String;
  String get description => values['description'] as String? ?? '';
  String get regionCode => values['region_code'] as String? ?? '';
  String get region =>
      ActivityRegions.forCode(regionCode)?.label ??
      values['region_label'] as String? ??
      regionCode;
  List<String> get interests =>
      List<String>.from(values['interests'] as List? ?? []);
  bool get closed => values['status'] == 'closed';
  bool get owner => values['my_membership_status'] == 'owner';
  ClubMembership get membership => ClubMembership(
    id: id,
    name: name,
    filterLabel: name,
    role: ClubRole.leader,
    region: region,
    interest: interests.join(' / '),
    description: description,
  );
}

class ClubApplication {
  ClubApplication(Map<String, dynamic> values)
    : values = Map.unmodifiable(values) {
    if (values['id'] is! String ||
        values['group_id'] is! String ||
        ![
          'pending',
          'approved',
          'rejected',
          'canceled',
        ].contains(values['status']) ||
        DateTime.tryParse(values['created_at'] as String? ?? '') == null) {
      throw const ApiException('가입 신청 정보를 다시 확인해 주세요.');
    }
  }
  final Map<String, dynamic> values;
  String get id => values['id'] as String;
  String get groupId => values['group_id'] as String;
  String get name => (values['applicant_name'] as String? ?? '').trim().isEmpty
      ? '신청 회원'
      : values['applicant_name'] as String;
  String get status => values['status'] as String;
  String get statusLabel => switch (status) {
    'approved' => '승인',
    'rejected' => '거절',
    'canceled' => '취소',
    _ => '대기',
  };
  // The current API has no application message. Only explicit preview fixtures
  // provide this design content; it must never be invented for real applicants.
  String get message => values['message'] as String? ?? '';
  String get when {
    final resolved = values['resolved_at'] as String?;
    final time = DateTime.parse(
      resolved ?? values['created_at'] as String,
    ).toUtc().add(const Duration(hours: 9));
    return '${clubTimeLabel(time)} ${resolved == null ? '신청' : statusLabel}';
  }
}

String clubTimeLabel(DateTime date) =>
    '${date.month}월 ${date.day}일 ${date.hour < 12 ? '오전' : '오후'} '
    '${date.hour % 12 == 0 ? 12 : date.hour % 12}시'
    '${date.minute == 0 ? '' : ' ${date.minute}분'}';

class ClubHasMeetings implements Exception {
  const ClubHasMeetings(this.meetings);
  final List<MeetingDetail> meetings;
}

abstract class ClubManagementRepository {
  String get account;
  bool get limitedHistory => false;
  Future<ManagedClub> load(String id);
  Future<ManagedClub> create(Map<String, dynamic> fields);
  Future<ManagedClub> edit(String id, Map<String, dynamic> fields);
  Future<List<ClubApplication>> applications(String id);
  Future<ClubApplication> decide(
    String id,
    ClubApplication request,
    bool approve,
  );
  Future<List<MeetingDetail>> schedules(String id);
  Future<ManagedClub> close(String id);
}

class ApiClubManagementRepository extends ClubManagementRepository {
  ApiClubManagementRepository(this.meetings);
  final ApiMeetingRepository meetings;
  ApiClient get api => meetings.api;
  @override
  String get account =>
      '${api.config.origin}/${api.config.userId}/${api.config.seniorId}';
  // The documented queue exposes pending applications, without a history route.
  @override
  bool get limitedHistory => true;
  final _reviewed = <String, ClubApplication>{};
  String? _historyAccount;
  void _check(String started) {
    if (started != account) throw const ApiException('계정이 변경됐어요. 다시 열어 주세요.');
  }

  ManagedClub _group(dynamic value, {String? id, bool mutation = false}) {
    try {
      final group = ManagedClub(Map<String, dynamic>.from(value as Map));
      if (id != null && group.id != id) throw const FormatException();
      return group;
    } on Object {
      throw ApiException('동호회 처리 결과를 확인하지 못했어요.', uncertain: mutation);
    }
  }

  void _cache(ManagedClub group) => meetings.groups = [
    ...meetings.groups.where((g) => g['id'] != group.id),
    group.values,
  ];
  @override
  Future<ManagedClub> load(String id) async {
    final started = account;
    final data = await api.request('GET', 'groups/$id');
    _check(started);
    final group = _group(data, id: id);
    _cache(group);
    return group;
  }

  Future<ManagedClub> _owner(
    String id,
    String started, {
    bool allowClosed = false,
  }) async {
    _check(started);
    final group = await load(id);
    _check(started);
    if (!group.owner || group.values['owner_id'] != api.config.seniorId) {
      throw const ApiException('동호회 회장만 관리할 수 있어요.', status: 403);
    }
    if (group.closed && !allowClosed) {
      throw const ApiException('운영이 종료된 동호회예요.');
    }
    return group;
  }

  @override
  Future<ManagedClub> create(Map<String, dynamic> fields) async {
    final started = account;
    final data = await api.request('POST', 'groups', body: fields);
    _check(started);
    final group = _group(data, mutation: true);
    if (!group.owner || group.values['owner_id'] != api.config.seniorId) {
      throw const ApiException('생성 결과를 확인해 주세요.', uncertain: true);
    }
    _cache(group);
    return group;
  }

  @override
  Future<ManagedClub> edit(String id, Map<String, dynamic> fields) async {
    final started = account;
    await _owner(id, started);
    final data = await api.request('PATCH', 'groups/$id', body: fields);
    _check(started);
    final group = _group(data, id: id, mutation: true);
    _cache(group);
    return group;
  }

  @override
  Future<List<ClubApplication>> applications(String id) async {
    final started = account;
    await _owner(id, started);
    final rows = await api.all('groups/$id/join-requests');
    _check(started);
    if (_historyAccount != started) {
      _reviewed.clear();
      _historyAccount = started;
    }
    final result = <String, ClubApplication>{
      for (final row in _reviewed.values.where((r) => r.groupId == id))
        row.id: row,
    };
    for (final value in rows) {
      final row = ClubApplication(value);
      if (row.groupId != id) throw const ApiException('가입 신청 목록을 다시 확인해 주세요.');
      result[row.id] = row;
    }
    return result.values.toList();
  }

  @override
  Future<ClubApplication> decide(
    String id,
    ClubApplication request,
    bool approve,
  ) async {
    final started = account;
    await _owner(id, started);
    if (request.groupId != id || request.status != 'pending') {
      throw const ApiException('대기 중인 신청을 다시 확인해 주세요.');
    }
    final status = approve ? 'approved' : 'rejected';
    final data = await api.request(
      'PATCH',
      'groups/$id/join-requests/${request.id}',
      body: {'status': status},
    );
    _check(started);
    final ClubApplication result;
    try {
      result = ClubApplication(Map<String, dynamic>.from(data as Map));
      if (result.id != request.id ||
          result.groupId != id ||
          result.status != status) {
        throw const FormatException();
      }
    } on Object {
      throw const ApiException('신청 처리 결과를 다시 조회해 주세요.', uncertain: true);
    }
    if (_historyAccount != started) _reviewed.clear();
    _historyAccount = started;
    _reviewed[result.id] = result;
    return result;
  }

  @override
  Future<List<MeetingDetail>> schedules(String id) async {
    final started = account;
    await _owner(id, started, allowClosed: true);
    final rows = await api.all('meetings', query: {'group_id': id});
    _check(started);
    final result = rows.map(meetings.decodeMeeting).toList();
    if (result.any((m) => m.clubId != id)) {
      throw const ApiException('모임 일정을 다시 확인해 주세요.');
    }
    meetings.meetings = [
      ...meetings.meetings.where((m) => m.clubId != id),
      ...result,
    ];
    return result;
  }

  @override
  Future<ManagedClub> close(String id) async {
    final started = account;
    await _owner(id, started);
    final upcoming = blockingClubMeetings(await schedules(id), koreaNow());
    _check(started);
    if (upcoming.isNotEmpty) throw ClubHasMeetings(upcoming);
    final data = await api.request(
      'PATCH',
      'groups/$id',
      body: {'status': 'closed'},
    );
    _check(started);
    final group = _group(data, id: id, mutation: true);
    if (!group.closed) {
      throw const ApiException('운영 종료 결과를 확인해 주세요.', uncertain: true);
    }
    _cache(group);
    return group;
  }
}

List<MeetingDetail> blockingClubMeetings(
  List<MeetingDetail> meetings,
  DateTime now,
) => meetings
    .where(
      (m) =>
          m.status != 'canceled' &&
          m.status != 'completed' &&
          (m.endAt ?? m.startAt)?.isAfter(now) == true,
    )
    .toList();

/// Explicit design fixtures, never used as a fallback for failed API requests.
class LocalClubManagementRepository extends ClubManagementRepository {
  bool created = false;
  LocalClubManagementRepository({
    int processed = 0,
    bool hasMeetings = false,
    ManagedClub? initialGroup,
  }) {
    if (initialGroup != null) group = initialGroup;
    requests = [
      for (var i = 0; i < 3; i++)
        ClubApplication({
          'id': 'request-$i',
          'group_id': group.id,
          'senior_id': 'applicant-$i',
          'applicant_name': ['느린걸음', '들꽃', '책마루'][i],
          'status': i < processed
              ? (i == 0 ? 'approved' : 'rejected')
              : 'pending',
          'created_at': [
            '2026-11-28T09:00:00+09:00',
            '2026-11-28T09:15:00+09:00',
            '2026-11-28T09:40:00+09:00',
          ][i],
          'resolved_at': i < processed
              ? '2026-11-28T10:0${i * 5}:00+09:00'
              : null,
          'message': [
            '동네 이웃들과 함께\n천천히 걷고 싶어요',
            '이웃들과 산책하며\n새로운 친구를 만나고 싶어요',
            '책 이야기도 나누고\n꾸준히 걷고 싶어요',
          ][i],
        }),
    ];
    if (hasMeetings) {
      meetings = [
        for (var i = 0; i < 2; i++)
          MeetingDetail(
            id: 'walk-$i',
            title: ['목요일 저녁 산책', '함께 걷는 동네 한 바퀴'][i],
            category: '산책 · 모집 중',
            when: '12월 ${3 + i * 7}일 오후 4시',
            location: '보라매공원',
            participants: 6,
            capacity: 8,
            clubId: group.id,
            clubName: group.name,
            status: 'recruiting',
            ownerId: 'local',
            startAt: DateTime(2026, 12, 3 + i * 7, 16),
            endAt: DateTime(2026, 12, 3 + i * 7, 17),
          ),
      ];
    }
  }
  ManagedClub group = ManagedClub({
    'id': 'walking',
    'name': '동작구 걷기 동호회',
    'owner_id': 'local',
    'my_membership_status': 'owner',
    'region_code': '11590',
    'status': 'active',
    'interests': ['산책', '건강'],
    'description': '매주 동네 공원을 천천히 걸어요\n반복해서 만나며 이웃과 친해져요\n처음 오시는 분도 환영합니다',
  });
  late List<ClubApplication> requests;
  List<MeetingDetail> meetings = [];
  @override
  String get account => 'local';
  @override
  Future<ManagedClub> load(String id) async => group;
  @override
  Future<ManagedClub> create(Map<String, dynamic> fields) async {
    created = true;
    requests = [];
    meetings = [];
    return group = ManagedClub({
      ...group.values,
      ...fields,
      'id': 'local-club-${DateTime.now().microsecondsSinceEpoch}',
    });
  }

  @override
  Future<ManagedClub> edit(String id, Map<String, dynamic> fields) async =>
      group = ManagedClub({...group.values, ...fields});
  @override
  Future<List<ClubApplication>> applications(String id) async => [...requests];
  @override
  Future<ClubApplication> decide(
    String id,
    ClubApplication request,
    bool approve,
  ) async {
    final result = ClubApplication({
      ...request.values,
      'status': approve ? 'approved' : 'rejected',
      'resolved_at': '2026-11-28T10:00:00+09:00',
    });
    requests = [
      for (final row in requests)
        if (row.id == result.id) result else row,
    ];
    return result;
  }

  @override
  Future<List<MeetingDetail>> schedules(String id) async => [...meetings];
  @override
  Future<ManagedClub> close(String id) async {
    if (meetings.isNotEmpty) throw ClubHasMeetings(meetings);
    return group = ManagedClub({...group.values, 'status': 'closed'});
  }
}
