enum MeetingRegistration { notRegistered, confirmed, canceled }

class MeetingDetail {
  const MeetingDetail({
    required this.id,
    required this.title,
    required this.category,
    required this.when,
    required this.location,
    required this.participants,
    required this.capacity,
    this.summary = '관심사가 같은 이웃과\n함께하는 모임이에요.',
    this.description = '일정과 장소를 확인하고 함께해 주세요.',
    this.organizer = '모임 작성자',
    this.organizerInfo = '함께하는 동네 이웃',
    this.isStarted = false,
    this.startAt,
    this.endAt,
    this.deadlineAt,
    this.district,
    this.interest,
    this.clubId,
    this.clubName,
    this.status,
    this.ownerId,
  });
  final String id;
  final String title;
  final String category;
  final String summary;
  final String when;
  final String location;
  final int participants;
  final int capacity;
  final String description;
  final String organizer;
  final String organizerInfo;

  /// An API eligibility flag; fixed sample dates do not drive the demo clock.
  final bool isStarted;
  final DateTime? startAt;
  final DateTime? endAt;
  final DateTime? deadlineAt;
  final String? district;
  final String? interest;
  final String? clubId;
  final String? clubName;
  final String? status;
  final String? ownerId;
  bool get registrationClosed =>
      status != null &&
      (status != 'recruiting' ||
          (deadlineAt != null && !deadlineAt!.isAfter(_koreaNow())));
  static DateTime _koreaNow() {
    final now = DateTime.now().toUtc().add(const Duration(hours: 9));
    return DateTime(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute,
      now.second,
    );
  }

  static const sample = MeetingDetail(
    id: 'morning-walk',
    title: '아침 공원 산책',
    category: '산책 · 모집 중',
    summary: '천천히 걸으며\n이웃과 인사를 나눠요.',
    when: '11월 12일 (목) 오전 10시',
    location: '보라매공원 정문 앞',
    participants: 6,
    capacity: 8,
    description:
        '공원 둘레길을 1시간 정도 걸어요.\n편한 신발과 물 한 병만 준비하세요.\n참가비 없이 누구나 함께할 수 있어요.',
    organizer: '동네산책',
    organizerInfo: '함께 걸어요 · 동네 이웃 8명',
  );
}

class MeetingComment {
  const MeetingComment({
    required this.id,
    required this.authorId,
    required this.author,
    required this.body,
    this.parentId,
    this.isOrganizer = false,
    this.edited = false,
    this.deleted = false,
  });
  final String id;
  final String authorId;
  final String author;
  final String body;
  final String? parentId;
  final bool isOrganizer;
  final bool edited;
  final bool deleted;

  MeetingComment update({String? body, bool? deleted}) => MeetingComment(
    id: id,
    authorId: authorId,
    author: author,
    body: body ?? this.body,
    parentId: parentId,
    isOrganizer: isOrganizer,
    edited: body != null || edited,
    deleted: deleted ?? this.deleted,
  );
}

class MeetingSnapshot {
  MeetingSnapshot({
    required this.meeting,
    required this.participants,
    this.registration = MeetingRegistration.notRegistered,
    List<MeetingComment> comments = const [],
  }) : comments = List.unmodifiable(comments);
  final MeetingDetail meeting;
  final int participants;
  final MeetingRegistration registration;
  final List<MeetingComment> comments;

  MeetingSnapshot copy({
    MeetingDetail? meeting,
    int? participants,
    MeetingRegistration? registration,
    List<MeetingComment>? comments,
  }) => MeetingSnapshot(
    meeting: meeting ?? this.meeting,
    participants: participants ?? this.participants,
    registration: registration ?? this.registration,
    comments: comments ?? this.comments,
  );

  static MeetingSnapshot initial(MeetingDetail meeting) => MeetingSnapshot(
    meeting: meeting,
    participants: meeting.participants,
    comments: meeting.id == 'morning-walk'
        ? const [
            MeetingComment(
              id: 'host-comment',
              authorId: 'host',
              author: '동네산책',
              body: '편한 신발로 오세요!',
              isOrganizer: true,
            ),
            MeetingComment(
              id: 'my-comment',
              authorId: 'sunny',
              author: '햇살산책',
              body: '편한 신발을 챙겨 갈게요!',
            ),
          ]
        : const [],
  );
}
