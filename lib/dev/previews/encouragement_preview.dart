import '../../features/meetings/encouragement_page.dart';
import '../../features/meetings/encouragement_repository.dart';
import '../../features/meetings/meeting_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../design_system/redesign/redesign.dart';
import '../../features/meetings/encouragement_inbox.dart';
import '../../features/meetings/member_encouragements.dart';

EncouragementInboxPage memberEncouragementPreview({bool empty = false}) =>
    memberEncouragementPage(
      groupId: 'walking',
      groupName: '동작구 걷기 동호회',
      member: const EncouragementMember('youngsu', '김영수'),
      repository: PreviewEncouragementInboxRepository(
        empty: empty,
        member: true,
      ),
      card: SiniearGroupCard(
        group: '동작구 걷기 동호회',
        displayName: '김영수',
        membership: '가입 1년차 · 2026.11.01 가입',
        activityTitle: '신규 회원',
        activityTier: empty ? 'silver' : 'diamond',
        badge: SvgPicture.asset(
          'assets/cards/group-badge-preview.svg',
          width: 56,
          height: 56,
        ),
        avatarImage: const AssetImage('assets/cards/card-avatar.png'),
      ),
    );

EncouragementInboxPage encouragementInboxPreview() => EncouragementInboxPage(
  repository: PreviewEncouragementInboxRepository(),
  groupId: 'walking',
  card: SiniearGroupCard(
    group: '동작구 걷기 동호회',
    displayName: '햇살산책',
    membership: '가입 1년차 · 2026.11.01 가입',
    activityTitle: '신규 회원',
    activityTier: 'silver',
    badge: SvgPicture.asset(
      'assets/cards/group-badge-preview.svg',
      width: 56,
      height: 56,
    ),
    avatarImage: const AssetImage('assets/cards/card-avatar.png'),
  ),
);

class PreviewEncouragementInboxRepository extends EncouragementInboxRepository {
  PreviewEncouragementInboxRepository({
    this.empty = false,
    this.member = false,
  });
  final bool empty, member;
  @override
  String get account => 'preview';
  @override
  Future<EncouragementInboxData> load(String groupId, {String? cursor}) async =>
      EncouragementInboxData({
        'items': empty
            ? []
            : [
                {
                  'id': 'first',
                  'tags': ['kind', 'fun'],
                  'text': member
                      ? '처음 만났는데 반갑게 인사해 주셔서 편안했어요'
                      : '처음 왔는데 편하게 이야기해 주셔서 고마웠어요',
                  'created_at': '2026-11-28T05:00:00Z',
                },
                {
                  'id': 'second',
                  'tags': ['sociable', 'fun'],
                  'text': member
                      ? '뒤처지는 이웃을 기다려주셔서 고마웠어요'
                      : '산책하는 동안 제 이야기를 잘 들어주셔서 즐거웠어요',
                  'created_at': '2026-11-21T05:00:00Z',
                },
              ],
        'tag_counts': [
          for (final tag in encouragementTags.keys)
            {
              'tag': tag,
              'count': empty
                  ? 0
                  : (member
                            ? const {
                                'kind': 10,
                                'fun': 8,
                                'dependable': 4,
                                'sociable': 3,
                                'responsible': 2,
                              }
                            : const {
                                'kind': 3,
                                'fun': 2,
                                'dependable': 1,
                                'sociable': 2,
                                'responsible': 1,
                              })[tag] ??
                        0,
            },
        ],
        'next_cursor': null,
      });
}

EncouragementPage encouragementPreview() => EncouragementPage(
  meeting: MeetingDetail(
    id: 'review-preview',
    title: '함께 걷는 동네 한 바퀴',
    category: '산책',
    when: '11월 28일',
    location: '보라매공원',
    participants: 3,
    capacity: 8,
    clubId: 'walking',
    startAt: DateTime(2026, 11, 28, 16),
    endAt: DateTime(2026, 11, 28, 17),
  ),
  repository: PreviewEncouragementRepository(),
  store: MemoryEncouragementStore(),
  now: () => DateTime(2026, 11, 29),
);

/// Explicit development fixtures, never used as a fallback for API failures.
class PreviewEncouragementRepository extends EncouragementRepository {
  @override
  String get account => 'preview';
  @override
  Future<List<EncouragementRecipient>> recipients(String groupId) async =>
      const [
        EncouragementRecipient('youngsu', '김영수'),
        EncouragementRecipient('jeonghee', '박정희'),
        EncouragementRecipient('jeongsuk', '이정숙'),
      ];
  @override
  Future<Map<String, dynamic>> send(
    String meetingId,
    Map<String, dynamic> body,
    String key,
  ) async => {
    'id': key,
    'meeting_id': meetingId,
    'tags': body['tags'],
    'text': body['text'],
    'created_at': '2026-11-29T00:00:00Z',
    'version': 1,
  };
}
