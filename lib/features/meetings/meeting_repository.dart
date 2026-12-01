import 'package:flutter/widgets.dart';
import 'meeting_data.dart';
import 'meeting_draft.dart';
import '../explore/club_meetings_data.dart';

class MeetingRequestException implements Exception {
  const MeetingRequestException(this.message);
  final String message;
}

/// Shared contract for server-backed and local meeting state.
abstract class MeetingRepository {
  bool get isRemote => false;
  bool get supportsComments => true;
  Future<MeetingSnapshot> load(MeetingDetail meeting) async => read(meeting);
  Future<MeetingSnapshot> loadComments(MeetingDetail meeting) async =>
      read(meeting);
  List<MeetingSnapshot> get createdMeetings;
  List<MeetingSnapshot> get registrationHistory => const [];
  Future<MeetingSnapshot> create(MeetingDraft draft);
  String get currentUserId;
  MeetingSnapshot read(MeetingDetail meeting);
  Future<MeetingSnapshot> register(MeetingDetail meeting);
  Future<MeetingSnapshot> cancel(MeetingDetail meeting);
  Future<MeetingSnapshot> saveComment(
    MeetingDetail meeting,
    String body, {
    String? id,
    String? parentId,
  });
  Future<MeetingSnapshot> deleteComment(MeetingDetail meeting, String id);
}

/// Explicit local demo storage. No timer or simulated HTTP success is used.
class InMemoryMeetingRepository extends MeetingRepository {
  InMemoryMeetingRepository({
    List<MeetingSnapshot> initial = const [],
    DateTime Function()? now,
    List<ClubMembership> Function()? memberships,
  }) : _now = now ?? koreaNow,
       _memberships = memberships ?? _noMemberships {
    for (final snapshot in initial) {
      _meetings[snapshot.meeting.id] = snapshot;
    }
  }
  final Map<String, MeetingSnapshot> _meetings = {};
  @override
  List<MeetingSnapshot> get registrationHistory => _meetings.values
      .where((row) => row.registration != MeetingRegistration.notRegistered)
      .toList();
  int _commentSequence = 0;
  int _createdSequence = 0;
  final DateTime Function() _now;
  static List<ClubMembership> _noMemberships() => const [];
  final List<ClubMembership> Function() _memberships;
  final List<String> _createdIds = [];
  @override
  List<MeetingSnapshot> get createdMeetings =>
      List.unmodifiable(_createdIds.map((id) => _meetings[id]!));

  @override
  Future<MeetingSnapshot> create(MeetingDraft draft) async {
    ClubMembership? club;
    if (draft.clubId != null) {
      final eligible = _memberships().where(
        (item) =>
            item.id == draft.clubId &&
            item.status == ClubMembershipStatus.approved,
      );
      if (eligible.isEmpty) {
        throw const MeetingRequestException('가입 승인된 동호회 회원만 일정을 게시할 수 있어요.');
      }
      club = eligible.first;
    }
    final errors = draft.validate(_now());
    if (errors.isNotEmpty) throw MeetingRequestException(errors.values.first);
    String id;
    do {
      id = 'created-${++_createdSequence}';
    } while (_meetings.containsKey(id));
    final meeting = MeetingDetail(
      id: id,
      title: draft.title.trim(),
      category: '${draft.interest!.label} · 모집 중',
      interest: draft.interest!.label,
      clubId: club?.id,
      clubName: club?.name,
      district: draft.district,
      when:
          '${meetingDateLabel(draft.startAt!)} ${meetingTimeLabel(draft.startAt!)}',
      startAt: draft.startAt,
      endAt: draft.endAt,
      deadlineAt: draft.deadlineAt,
      location: draft.location.trim(),
      participants: 0,
      capacity: draft.capacity!,
      description: draft.description.trim(),
      summary: '관심사가 같은 이웃과\n함께하는 모임이에요.',
      organizer: '햇살산책',
      organizerInfo: club == null ? '번개모임 작성자' : '동호회 모임 개설자',
    );
    final result = _save(MeetingSnapshot.initial(meeting));
    _createdIds.insert(0, id);
    return result;
  }

  @override
  String get currentUserId => 'sunny';
  @override
  MeetingSnapshot read(MeetingDetail meeting) =>
      _meetings.putIfAbsent(meeting.id, () => MeetingSnapshot.initial(meeting));
  MeetingSnapshot _save(MeetingSnapshot snapshot) =>
      _meetings[snapshot.meeting.id] = snapshot;

  @override
  Future<MeetingSnapshot> register(MeetingDetail meeting) async {
    if (meeting.clubId != null &&
        !_memberships().any(
          (item) =>
              item.id == meeting.clubId &&
              item.status == ClubMembershipStatus.approved,
        )) {
      throw const MeetingRequestException('가입이 승인된 동호회 회원만 참가할 수 있어요.');
    }
    final value = read(meeting);
    if (value.registration == MeetingRegistration.confirmed) return value;
    if (meeting.isStarted ||
        (meeting.startAt != null && !meeting.startAt!.isAfter(_now()))) {
      throw const MeetingRequestException('이미 시작된 모임은 신청할 수 없어요.');
    }
    if (value.participants >= meeting.capacity) {
      throw const MeetingRequestException('남은 자리가 없어요.');
    }
    if (meeting.deadlineAt != null && !meeting.deadlineAt!.isAfter(_now())) {
      throw const MeetingRequestException('신청 마감 시각이 지났어요.');
    }
    return _save(
      value.copy(
        participants: value.participants + 1,
        registration: MeetingRegistration.confirmed,
      ),
    );
  }

  @override
  Future<MeetingSnapshot> cancel(MeetingDetail meeting) async {
    final value = read(meeting);
    if (value.registration != MeetingRegistration.confirmed) return value;
    if (meeting.isStarted ||
        (meeting.startAt != null && !meeting.startAt!.isAfter(_now()))) {
      throw const MeetingRequestException('모임 시작 전까지만 취소할 수 있어요.');
    }
    return _save(
      value.copy(
        participants: value.participants > 0 ? value.participants - 1 : 0,
        registration: MeetingRegistration.canceled,
      ),
    );
  }

  @override
  Future<MeetingSnapshot> saveComment(
    MeetingDetail meeting,
    String body, {
    String? id,
    String? parentId,
  }) async {
    final text = body.trim();
    if (text.isEmpty) throw const MeetingRequestException('내용을 입력해 주세요.');
    if (text.length > 5000) {
      throw const MeetingRequestException('내용은 5000자 이내로 입력해 주세요.');
    }
    final value = read(meeting);
    final comments = value.comments.toList();
    if (id != null) {
      final index = comments.indexWhere((comment) => comment.id == id);
      if (index < 0 ||
          comments[index].deleted ||
          comments[index].authorId != currentUserId) {
        throw const MeetingRequestException('본인 댓글만 수정할 수 있어요.');
      }
      comments[index] = comments[index].update(body: text);
    } else {
      if (parentId != null &&
          !comments.any(
            (comment) => comment.id == parentId && !comment.deleted,
          )) {
        throw const MeetingRequestException('답글을 달 댓글을 찾을 수 없어요.');
      }
      comments.add(
        MeetingComment(
          id: 'local-${++_commentSequence}',
          authorId: currentUserId,
          author: '햇살산책',
          body: text,
          parentId: parentId,
        ),
      );
    }
    return _save(value.copy(comments: comments));
  }

  @override
  Future<MeetingSnapshot> deleteComment(
    MeetingDetail meeting,
    String id,
  ) async {
    final value = read(meeting);
    final index = value.comments.indexWhere((comment) => comment.id == id);
    if (index < 0 || value.comments[index].authorId != currentUserId) {
      throw const MeetingRequestException('본인 댓글만 삭제할 수 있어요.');
    }
    final comments = value.comments.toList();
    comments[index] = comments[index].update(deleted: true);
    return _save(value.copy(comments: comments));
  }
}

class MeetingRepositoryScope extends InheritedWidget {
  const MeetingRepositoryScope({
    super.key,
    required this.repository,
    required super.child,
  });
  final MeetingRepository repository;
  static MeetingRepository? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<MeetingRepositoryScope>()
      ?.repository;
  @override
  bool updateShouldNotify(MeetingRepositoryScope oldWidget) =>
      repository != oldWidget.repository;
}
