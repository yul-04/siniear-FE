import '../explore/explore_data.dart';
import '../home/home_data.dart';
import 'meeting_data.dart';

MeetingDetail detailFromExplore(ExploreMeeting meeting) {
  final walk = meeting.id == MeetingDetail.sample.id;
  return MeetingDetail(
    id: meeting.id,
    title: meeting.title,
    category: meeting.category,
    when: meeting.when,
    location: walk && meeting.location == '보라매공원'
        ? MeetingDetail.sample.location
        : meeting.location,
    participants: meeting.participants,
    capacity: meeting.capacity,
    summary: walk ? MeetingDetail.sample.summary : '관심사가 같은 이웃과\n함께하는 모임이에요.',
    description: walk
        ? MeetingDetail.sample.description
        : '일정과 장소를 확인하고 함께해 주세요.',
    organizer: walk ? MeetingDetail.sample.organizer : '모임 작성자',
    organizerInfo: walk ? MeetingDetail.sample.organizerInfo : '함께하는 동네 이웃',
  );
}

MeetingDetail detailFromRecommendation(MeetingSummary meeting) {
  if (meeting.id == MeetingDetail.sample.id) return MeetingDetail.sample;
  return MeetingDetail(
    id: meeting.id ?? 'recommendation-${meeting.title}',
    title: meeting.title,
    category: meeting.category,
    when: meeting.when,
    location: meeting.where,
    participants: 0,
    capacity: 0,
  );
}
