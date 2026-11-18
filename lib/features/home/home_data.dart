/// Figma sample content, replaced with API data when the backend is connected.
class HomeData {
  const HomeData({
    required this.nickname,
    required this.region,
    required this.today,
    required this.appointmentTitle,
    required this.appointmentTime,
    required this.appointmentLocation,
    required this.recommendation,
    this.hasRecommendation = true,
  });

  final String nickname;
  final String region;
  final String today;
  final String appointmentTitle;
  final String appointmentTime;
  final String appointmentLocation;
  final MeetingSummary recommendation;
  final bool hasRecommendation;

  static const sample = HomeData(
    nickname: '햇살산책',
    region: '서울 동작구',
    today: '11월 11일 수요일',
    appointmentTitle: '함께 걷는 저녁 산책',
    appointmentTime: '오후 4시 · 1시간',
    appointmentLocation: '보라매공원 정문 앞',
    recommendation: MeetingSummary(
      id: 'morning-walk',
      category: '산책 · 처음 오셔도 좋아요',
      title: '아침 공원 산책',
      when: '11월 12일 (목) 오전 10시',
      where: '보라매공원 · 6명 참여',
    ),
  );
}

class MeetingSummary {
  const MeetingSummary({
    this.id,
    required this.category,
    required this.title,
    required this.when,
    required this.where,
  });

  final String category;
  final String? id;
  final String title;
  final String when;
  final String where;
}
