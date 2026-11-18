enum MeetingInterest {
  all('전체'),
  walk('산책'),
  hobby('취미'),
  exercise('운동');

  const MeetingInterest(this.label);
  final String label;
}

class ExploreMeeting {
  const ExploreMeeting({
    required this.id,
    required this.interest,
    required this.title,
    required this.when,
    required this.location,
    required this.participants,
    required this.capacity,
    required this.district,
    this.categoryLabel,
  });

  final String id;
  final MeetingInterest interest;
  final String title;
  final String when;
  final String location;
  final int participants;
  final int capacity;
  final String district;
  final String? categoryLabel;

  String get category => categoryLabel ?? '${interest.label} · 모집 중';
  String get where => '$location · $participants명 참여 / $capacity명';

  bool matches(
    String query,
    MeetingInterest selectedInterest,
    String selectedDistrict,
  ) {
    final terms = query
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((term) => term.isNotEmpty);
    final searchable = '$title ${interest.label} $when $location $district'
        .toLowerCase();
    return district == selectedDistrict &&
        (selectedInterest == MeetingInterest.all ||
            selectedInterest == interest) &&
        terms.every(searchable.contains);
  }
}

class ExploreData {
  const ExploreData({
    required this.meetings,
    this.initialDistrict = '동작구',
    this.districts = const ['동작구', '관악구', '영등포구'],
    this.reportedTotal,
  });

  final List<ExploreMeeting> meetings;
  final String initialDistrict;
  final List<String> districts;

  /// Figma reports 12 nearby meetings but supplies two preview cards.
  /// Replace both total and records together when connecting the API.
  final int? reportedTotal;

  static const sample = ExploreData(
    reportedTotal: 12,
    meetings: [
      ExploreMeeting(
        id: 'morning-walk',
        interest: MeetingInterest.walk,
        title: '아침 공원 산책',
        when: '11월 12일 (목) 오전 10시',
        location: '보라매공원',
        participants: 6,
        capacity: 8,
        district: '동작구',
      ),
      ExploreMeeting(
        id: 'drawing-class',
        interest: MeetingInterest.hobby,
        title: '도란도란 그림 교실',
        when: '11월 13일 (금) 오후 2시',
        location: '동작문화원',
        participants: 4,
        capacity: 6,
        district: '동작구',
      ),
    ],
  );
}
