enum ClubMembershipStatus { approved, pending }

enum ClubRole { member, leader }

class ClubMembership {
  const ClubMembership({
    required this.id,
    required this.name,
    required this.filterLabel,
    this.status = ClubMembershipStatus.approved,
    this.role = ClubRole.member,
    this.interest = '산책',
    this.region = '서울 동작구',
    this.description = '동호회 회원들과 함께하는 모임',
    this.memberSummary,
  });

  final String id;
  final String name;
  final String filterLabel;
  final ClubMembershipStatus status;
  final ClubRole role;
  final String interest;
  final String region;
  final String description;
  final String? memberSummary;
}

class ClubMeeting {
  const ClubMeeting({
    required this.id,
    required this.clubId,
    required this.title,
    required this.when,
    required this.location,
    required this.participants,
  });

  final String id;
  final String clubId;
  final String title;
  final String when;
  final String location;
  final int participants;

  String get members => '$location · 회원 $participants명 참여';
}

class ClubMeetingsData {
  const ClubMeetingsData({required this.memberships, required this.meetings});

  final List<ClubMembership> memberships;
  final List<ClubMeeting> meetings;

  List<ClubMembership> get approvedClubs => memberships
      .where((club) => club.status == ClubMembershipStatus.approved)
      .toList();

  List<ClubMembership> get managedClubs =>
      approvedClubs.where((club) => club.role == ClubRole.leader).toList();

  bool get canCreateMeeting => approvedClubs.isNotEmpty;

  List<ClubMeeting> meetingsFor(String? clubId) {
    final approvedIds = approvedClubs.map((club) => club.id).toSet();
    return meetings
        .where(
          (meeting) =>
              approvedIds.contains(meeting.clubId) &&
              (clubId == null || meeting.clubId == clubId),
        )
        .toList();
  }

  static const sample = ClubMeetingsData(
    memberships: [
      ClubMembership(
        id: 'walking',
        name: '동작구 걷기 동호회',
        filterLabel: '걷기 동호회',
        description: '매주 함께 걷는 우리 동네 산책 친구',
        memberSummary: '회원 32명 · 회장 승인 후 가입',
      ),
      ClubMembership(
        id: 'painting',
        name: '도란도란 그림 동호회',
        filterLabel: '그림 동호회',
        interest: '취미',
        description: '그림을 그리며 일상을 나누는 이웃',
        memberSummary: '회원 18명 · 회장 승인 후 가입',
      ),
    ],
    meetings: _sampleMeetings,
  );

  static const _sampleMeetings = [
    ClubMeeting(
      id: 'club-morning-walk',
      clubId: 'walking',
      title: '아침 공원 산책',
      when: '11월 12일 (목) 오전 10시',
      location: '보라매공원',
      participants: 6,
    ),
    ClubMeeting(
      id: 'club-watercolor',
      clubId: 'painting',
      title: '함께 그리는 수채화',
      when: '11월 13일 (금) 오후 2시',
      location: '동작문화원',
      participants: 4,
    ),
  ];

  static const leaderSample = ClubMeetingsData(
    memberships: [
      ClubMembership(
        id: 'walking',
        name: '동작구 걷기 동호회',
        filterLabel: '걷기 동호회',
        role: ClubRole.leader,
        description: '매주 함께 걷는 우리 동네 산책 친구',
      ),
      ClubMembership(
        id: 'painting',
        name: '도란도란 그림 동호회',
        filterLabel: '그림 동호회',
      ),
    ],
    meetings: _sampleMeetings,
  );
}
