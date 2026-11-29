import 'package:flutter/material.dart';
import '../../design_system/design_system.dart';
import '../explore/club_detail_page.dart';
import '../explore/club_meetings_data.dart';
import '../explore/club_selection_page.dart';
import '../explore/club_account_scope.dart';
import '../explore/club_directory_page.dart';
import '../explore/club_badge_preview.dart';
import '../explore/club_management_preview.dart';
import '../explore/explore_page.dart';
import 'meeting_comments.dart';
import 'meeting_controller.dart';
import 'meeting_create_page.dart';
import 'meeting_data.dart';
import 'meeting_detail_page.dart';
import 'meeting_registration_panel.dart';
import 'meeting_repository.dart';
import 'my_meetings_page.dart';

/// Explicit local fixtures for reviewing the migration without backend writes.
class MeetingRedesignPreviewPage extends StatefulWidget {
  const MeetingRedesignPreviewPage({super.key});
  @override
  State<MeetingRedesignPreviewPage> createState() =>
      _MeetingRedesignPreviewPageState();
}

class _MeetingRedesignPreviewPageState
    extends State<MeetingRedesignPreviewPage> {
  static const _club = ClubMembership(
    id: 'walking',
    name: '동작구 걷기 동호회',
    filterLabel: '걷기 동호회',
    description: '매주 동네 공원을 천천히 걸어요\n반복해서 만나며 이웃과 친해져요\n처음 오시는 분도 환영합니다',
    memberSummary: '회원 32명 · 매주 목요일',
  );
  static const _meeting = MeetingDetail(
    id: 'club-morning-walk',
    title: '아침 공원 산책',
    category: '산책 · 모집 중',
    summary: '천천히 걸으며\n이웃과 인사를 나눠요.',
    when: '11월 12일 (목) 오전 10시',
    location: '보라매공원 정문 앞',
    participants: 6,
    capacity: 8,
    clubId: 'walking',
    clubName: '동작구 걷기 동호회',
    description:
        '공원 둘레길을 1시간 정도 걸어요.\n편한 신발과 물 한 병만 준비하세요.\n참가비 없이 누구나 함께할 수 있어요.',
    organizer: '동네산책',
    organizerInfo: '함께 걸어요 · 동네 이웃 8명',
  );
  late final _repository = InMemoryMeetingRepository(
    memberships: () => ClubMeetingsData.leaderSample.memberships,
    initial: [
      MeetingSnapshot.initial(
        MeetingDetail.sample,
      ).copy(meeting: _meeting, comments: _comments),
      MeetingSnapshot.initial(
        MeetingDetail.sample,
      ).copy(registration: MeetingRegistration.confirmed, comments: _comments),
    ],
  );
  static const _comments = [
    MeetingComment(
      id: 'host-comment',
      authorId: 'host',
      author: '동네산책',
      body: '편한 신발로 오세요!\n물 한 병도 챙겨오시면 좋아요',
      isOrganizer: true,
    ),
    MeetingComment(
      id: 'my-comment',
      authorId: 'sunny',
      author: '햇살산책',
      body: '집 근처라서 반갑네요\n함께 걷는 시간이 기대돼요',
    ),
    MeetingComment(
      id: 'sample-reply',
      authorId: 'neighbor',
      author: '이웃산책',
      parentId: 'host-comment',
      body: '알려주셔서 고마워요!',
    ),
  ];
  Future<void> _open(int number) async {
    final leaderData = ClubMeetingsData(
      memberships: [ClubMeetingsData.leaderSample.memberships.first],
      meetings: const [
        ClubMeeting(
          id: 'thursday-walk',
          clubId: 'walking',
          title: '목요일 저녁 산책',
          when: '11월 19일 (목) 오후 4시',
          location: '보라매공원 정문',
          participants: 6,
        ),
      ],
    );
    if (number >= 19) {
      final controller = MeetingController(
        InMemoryMeetingRepository(
          initial: [
            MeetingSnapshot.initial(
              MeetingDetail.sample,
            ).copy(comments: _comments),
          ],
        ),
        MeetingDetail.sample,
      );
      try {
        if (number == 19) {
          await showDialog<bool>(
            context: context,
            builder: (_) =>
                const MeetingCancelDialog(meeting: MeetingDetail.sample),
          );
        } else if (number == 20 || number == 21) {
          final comment = controller.snapshot.comments.firstWhere(
            (c) => c.authorId == _repository.currentUserId,
          );
          if (number == 20) {
            await showMeetingCommentEdit(context, controller, comment);
          } else {
            await showMeetingCommentDelete(context, controller, comment);
          }
        } else {
          await showMeetingCommentComposer(context, controller);
        }
      } finally {
        controller.dispose();
      }
      return;
    }
    final Widget page = switch (number) {
      1 => MyMeetingsPage(
        repository: _calendarRepository(),
        today: DateTime(2026, 11, 29),
        initialDate: DateTime(2026, 11, 29),
        initialTab: MyMeetingTab.past,
        reviewedMeetingIds: const {'autumn-walk'},
      ),
      2 || 3 => MeetingRepositoryScope(
        repository: _repository,
        child: ExplorePage(
          initialTab: number == 2 ? ExploreTab.lightning : ExploreTab.clubs,
        ),
      ),
      4 => ClubDirectoryPage(
        data: const ClubMeetingsData(memberships: [], meetings: []),
        repository: _repository,
        publicClubs: ClubMeetingsData.sample.memberships,
        initialQuery: '동작구',
      ),
      5 => MeetingDetailPage(
        repository: InMemoryMeetingRepository(
          initial: [
            MeetingSnapshot.initial(
              MeetingDetail.sample,
            ).copy(comments: _comments),
          ],
        ),
      ),
      6 => MeetingDetailPage(meeting: _meeting, repository: _repository),
      7 => MeetingCreatePage(repository: _repository),
      8 => MeetingCreatePage(
        clubId: 'walking',
        clubData: leaderData,
        repository: _repository,
      ),
      9 => ClubSelectionPage(data: leaderData, repository: _repository),
      10 => ClubSelectionPage(
        data: const ClubMeetingsData(memberships: [], meetings: []),
        repository: _repository,
      ),
      11 || 12 || 13 || 14 => ClubDetailPage(
        club: _club,
        status: switch (number) {
          11 => ClubDetailStatus.visitor,
          12 => ClubDetailStatus.pending,
          13 => ClubDetailStatus.member,
          _ => ClubDetailStatus.leader,
        },
        data: leaderData,
        repository: _repository,
      ),
      15 => MeetingRepositoryScope(
        repository: _repository,
        child: const ExplorePage(
          initialTab: ExploreTab.clubs,
          clubData: ClubMeetingsData.leaderSample,
        ),
      ),
      16 => MeetingDetailPage(repository: _repository),
      _ => MyMeetingsPage(
        repository: InMemoryMeetingRepository(
          initial: [
            MeetingSnapshot.initial(
              MeetingDetail.sample,
            ).copy(registration: MeetingRegistration.canceled),
          ],
        ),
        initialTab: MyMeetingTab.canceled,
      ),
    };
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        allowSnapshotting: false,
        builder: (_) => ClubAccountScope(
          data: number == 10
              ? const ClubMeetingsData(memberships: [], meetings: [])
              : number <= 5
              ? ClubMeetingsData.sample
              : number == 15
              ? ClubMeetingsData.leaderSample
              : leaderData,
          child: page,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('M01–M36 화면 미리보기')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text(
          '서버에 저장하지 않는 데모 화면입니다. M17은 제외합니다.',
          style: SiniearTypography.formRegular,
        ),
        const SizedBox(height: 16),
        for (final (number, label) in const [
          (1, '내 모임 · 메인'),
          (2, '모임 탐색'),
          (3, '가입 동호회 모임'),
          (4, '다른 동호회 검색'),
          (5, '모임 상세 및 참가'),
          (6, '동호회 모임 상세 및 참가'),
          (7, '번개모임 작성'),
          (8, '동호회 모임 작성'),
          (9, '가입 동호회 선택'),
          (10, '가입 동호회 없음'),
          (11, '동호회 상세 · 가입 전'),
          (12, '동호회 가입 승인 대기'),
          (13, '동호회 상세 · 가입 승인 완료'),
          (14, '동호회 상세 · 모임장'),
          (15, '동호회 모임 탐색 · 모임장'),
          (16, '참가 신청 완료'),
          (18, '내 참가 신청 · 취소됨'),
          (19, '참가 신청 취소 확인'),
          (20, '댓글 수정 · 본인'),
          (21, '댓글 삭제 확인 · 본인'),
          (22, '새 댓글 작성'),
        ])
          ListTile(
            title: Text('M${number.toString().padLeft(2, '0')} · $label'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(number),
          ),
        for (final (code, label) in const [
          ('M23', '동호회 배지 · 등록 전'),
          ('M23-1', '동호회 배지 · 이미지 미리보기'),
          ('M23-2', '동호회 배지 · 등록 완료'),
        ])
          ListTile(
            title: Text('$code · $label'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => localBadgePreview(code)),
            ),
          ),
        for (final screen in clubManagementScreens.entries)
          ListTile(
            title: Text('${screen.key} · ${screen.value}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => localClubManagementPreview(screen.key),
              ),
            ),
          ),
      ],
    ),
  );
  InMemoryMeetingRepository _calendarRepository() => InMemoryMeetingRepository(
    initial: [
      MeetingSnapshot(
        meeting: MeetingDetail(
          id: 'evening-walk',
          title: '함께 걷는 동네 한 바퀴',
          category: '산책 · 모집 중',
          when: '오후 4시 ~ 5시',
          location: '보라매공원 정문 앞',
          participants: 8,
          capacity: 10,
          startAt: DateTime(2026, 11, 28, 16),
          endAt: DateTime(2026, 11, 28, 17),
          clubId: 'walking',
          clubName: '동작구 걷기 동호회',
        ),
        participants: 8,
        registration: MeetingRegistration.confirmed,
      ),
      MeetingSnapshot(
        meeting: MeetingDetail(
          id: 'autumn-walk',
          title: '가을 공원 산책',
          category: '산책 · 모집 중',
          when: '11월 12일 (목) 오전 10시',
          location: '보라매공원 산책길',
          participants: 6,
          capacity: 8,
          startAt: DateTime(2026, 11, 21, 10),
          endAt: DateTime(2026, 11, 21, 11),
          clubId: 'walking',
          clubName: '동작구 걷기 동호회',
        ),
        participants: 6,
        registration: MeetingRegistration.confirmed,
      ),
    ],
  );
}
