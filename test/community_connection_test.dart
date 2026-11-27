import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/api/api_config.dart';
import 'package:siniear_fe/api/api_meeting_repository.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/explore/club_detail_page.dart';
import 'package:siniear_fe/features/explore/club_meetings_data.dart';
import 'package:siniear_fe/features/meetings/meeting_data.dart';
import 'package:siniear_fe/features/meetings/meeting_controller.dart';
import 'package:siniear_fe/features/profile/group_recommendations.dart';
import 'package:siniear_fe/features/profile/interview_page.dart';
import 'package:siniear_fe/features/profile/interview_repository.dart';
import 'package:siniear_fe/features/profile/personal_card_repository.dart';
import 'package:siniear_fe/features/profile/profile_repository.dart';

const config = ApiConfig(
  origin: 'https://example.test',
  userId: 'user',
  seniorId: 'senior',
  token: 'token',
);
http.Response json(Object data, [int status = 200]) => http.Response(
  jsonEncode(data),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
Map<String, dynamic> page(List<Object> items, [String? cursor]) => {
  'items': items,
  'next_cursor': cursor,
};
Map<String, dynamic> comment(
  String id, {
  String? parent,
  String content = '함께해요',
  int replies = 0,
}) => {
  'id': id,
  'meeting_id': 'morning-walk',
  'post_id': null,
  'parent_comment_id': parent,
  'author_id': 'senior',
  'author_name': '햇살산책',
  'content': content,
  'reply_count': replies,
  'created_at': '2026-11-28T09:00:00+09:00',
  'updated_at': '2026-11-28T09:00:00+09:00',
};
Map<String, dynamic> group([String? status]) => {
  'id': 'g',
  'owner_id': 'other',
  'name': '동네 독서 모임',
  'description': '책을 함께 읽어요',
  'region_code': '11590',
  'interests': ['독서'],
  'status': 'active',
  'member_count': 5,
  'my_membership_status': status,
};
void size(WidgetTester t) {
  t.view.physicalSize = const Size(400, 1040);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

class Recommendations extends GroupRecommendationsRepository {
  int loads = 0;
  bool fail = false, empty = false;
  @override
  String get account => 'test';
  @override
  Future<List<RecommendedGroup>> load() async {
    loads++;
    if (fail) throw const ApiException('추천 조회 오류');
    if (empty) return [];
    return [
      RecommendedGroup({
        'group': group(),
        'reasons': ['관심사가 같아요'],
      }),
    ];
  }

  @override
  Future<void> open(BuildContext context, RecommendedGroup group) async {}
}

class CommentFailure extends ApiMeetingRepository {
  CommentFailure(super.api);
  @override
  Future<MeetingSnapshot> load(MeetingDetail meeting) async => read(meeting);
  @override
  Future<MeetingSnapshot> loadComments(MeetingDetail meeting) async =>
      throw const ApiException('댓글 조회 오류');
}

void main() {
  testWidgets(
    'Recommendation errors can be retried and an empty result is not replaced by sample clubs',
    (t) async {
      size(t);
      final recs = Recommendations()..fail = true;
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: Scaffold(body: GroupRecommendationsSection(repository: recs)),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('추천 조회 오류'), findsOneWidget);
      expect(find.text('동네 독서 모임'), findsNothing);
      recs.fail = false;
      recs.empty = true;
      await t.tap(find.text('추천 다시 불러오기'));
      await t.pumpAndSettle();
      expect(recs.loads, 2);
      expect(find.textContaining('아직 추천할 동호회가 없어요'), findsOneWidget);
    },
  );

  test(
    'Successful comment write followed by failed refresh is retried without another POST',
    () async {
      var posts = 0, reads = 0;
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          if (r.method == 'POST') {
            posts++;
            return json(comment('c', content: '확인된 댓글'), 201);
          }
          reads++;
          if (reads == 1) {
            return json({
              'error': {'message': '조회 실패'},
            }, 503);
          }
          return json(page([comment('c', content: '확인된 댓글')]));
        }),
      );
      final repo = ApiMeetingRepository(api);
      addTearDown(repo.dispose);
      await expectLater(
        repo.saveComment(MeetingDetail.sample, '확인된 댓글'),
        throwsA(isA<ApiException>()),
      );
      final result = await repo.saveComment(MeetingDetail.sample, '확인된 댓글');
      expect(posts, 1);
      expect(reads, 2);
      expect(result.comments.single.body, '확인된 댓글');
    },
  );
  test(
    'Comment loading failure does not become a meeting or registration failure',
    () async {
      final repo = CommentFailure(
        ApiClient(config, client: MockClient((_) async => json({}))),
      );
      final controller = MeetingController(repo, MeetingDetail.sample);
      addTearDown(controller.dispose);
      addTearDown(repo.dispose);
      await Future<void>.delayed(Duration.zero);
      expect(controller.loadError, isNull);
      expect(controller.commentsLoadError, '댓글 조회 오류');
      expect(controller.loading, isFalse);
      expect(
        controller.snapshot.participants,
        MeetingDetail.sample.participants,
      );
    },
  );
  testWidgets(
    'Join applies pending only after server success and retries an uncertain request with the same key',
    (t) async {
      size(t);
      final calls = <http.Request>[];
      final api = ApiClient(
        config,
        client: MockClient((request) async {
          calls.add(request);
          expect(request.method, 'POST');
          expect(request.url.path, '/api/groups/g/join-requests');
          expect(request.bodyBytes, isEmpty);
          expect(request.headers['Authorization'], 'Bearer token');
          if (calls.length == 1) {
            return json({
              'error': {'message': '신청 결과를 확인해 주세요.'},
            }, 503);
          }
          return json({
            'id': 'request',
            'group_id': 'g',
            'senior_id': 'senior',
            'status': 'pending',
          }, 201);
        }),
      );
      final repo = ApiMeetingRepository(api);
      addTearDown(repo.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ClubDetailPage(
            club: const ClubMembership(
              id: 'g',
              name: '동네 독서 모임',
              filterLabel: '독서',
            ),
            status: ClubDetailStatus.visitor,
            repository: repo,
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('동호회 가입 신청하기'));
      await t.pumpAndSettle();
      expect(find.text('동호회 가입 신청하기'), findsOneWidget);
      await t.tap(find.text('동호회 가입 신청하기'));
      await t.pumpAndSettle();
      expect(find.text('가입 승인 대기 중'), findsOneWidget);
      expect(calls.length, 2);
      expect(
        calls[0].headers['Idempotency-Key'],
        calls[1].headers['Idempotency-Key'],
      );
    },
  );

  test(
    'Meeting roots and replies use all pages and retain parent/author identity',
    () async {
      final calls = <http.Request>[];
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          calls.add(r);
          if (r.url.path == '/api/comments/c/replies') {
            return json(page([comment('reply', parent: 'c')]));
          }
          if (r.url.queryParameters['cursor'] == 'next') {
            return json(page([comment('second')]));
          }
          return json(page([comment('c', replies: 1)], 'next'));
        }),
      );
      final repo = ApiMeetingRepository(api);
      addTearDown(repo.dispose);
      final result = await repo.loadComments(MeetingDetail.sample);
      expect(result.comments.map((c) => c.id), ['c', 'second', 'reply']);
      expect(result.comments.last.parentId, 'c');
      expect(result.comments.first.author, '햇살산책');
      expect(
        calls.every((r) => r.method == 'GET' && r.bodyBytes.isEmpty),
        isTrue,
      );
      expect(calls[1].url.queryParameters['cursor'], 'next');
    },
  );

  test(
    'Comment create retries reuse key, edits and replies follow contract, deletion re-reads server',
    () async {
      final rows = <Map<String, dynamic>>[];
      final operations = <String, Map<String, dynamic>>{};
      final writes = <http.Request>[];
      var lose = true;
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          if (r.method == 'GET') {
            if (r.url.path == '/api/comments/c/replies') {
              return json(
                page(rows.where((c) => c['parent_comment_id'] == 'c').toList()),
              );
            }
            return json(
              page(
                rows
                    .where((c) => c['parent_comment_id'] == null)
                    .map(
                      (c) => {
                        ...c,
                        'reply_count': rows
                            .where((r) => r['parent_comment_id'] == c['id'])
                            .length,
                      },
                    )
                    .toList(),
              ),
            );
          }
          writes.add(r);
          if (r.method == 'POST') {
            final key = r.headers['Idempotency-Key']!;
            final value = operations.putIfAbsent(key, () {
              final row = comment(
                rows.isEmpty ? 'c' : 'reply',
                parent: r.url.path.contains('/replies') ? 'c' : null,
                content: jsonDecode(r.body)['content'],
              );
              rows.add(row);
              return row;
            });
            if (lose) {
              lose = false;
              return json({
                'error': {'message': '잠시 후 다시 시도'},
              }, 503);
            }
            return json(value, 201);
          }
          if (r.method == 'PATCH') {
            final row = rows.firstWhere(
              (c) => r.url.path.endsWith(c['id'] as String),
            );
            row['content'] = jsonDecode(r.body)['content'];
            return json(row);
          }
          rows.removeWhere((c) => r.url.path.endsWith(c['id'] as String));
          return http.Response('', 204);
        }),
      );
      final repo = ApiMeetingRepository(api);
      addTearDown(repo.dispose);
      await expectLater(
        repo.saveComment(MeetingDetail.sample, ' 첫 댓글 '),
        throwsA(isA<ApiException>()),
      );
      await repo.saveComment(MeetingDetail.sample, ' 첫 댓글 ');
      expect(rows.length, 1);
      expect(
        writes[0].headers['Idempotency-Key'],
        writes[1].headers['Idempotency-Key'],
      );
      await repo.saveComment(MeetingDetail.sample, '답글', parentId: 'c');
      expect(repo.read(MeetingDetail.sample).comments.last.parentId, 'c');
      await repo.saveComment(MeetingDetail.sample, '수정한 댓글', id: 'c');
      expect(repo.read(MeetingDetail.sample).comments.first.body, '수정한 댓글');
      await repo.deleteComment(MeetingDetail.sample, 'reply');
      expect(repo.read(MeetingDetail.sample).comments.length, 1);
      await expectLater(
        repo.saveComment(MeetingDetail.sample, ' '),
        throwsA(isA<Exception>()),
      );
    },
  );

  testWidgets(
    'Recommendations use server reasons and link to a fresh club detail with join enabled',
    (t) async {
      size(t);
      var loads = 0;
      String? status;
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          if (r.url.path == '/api/me/group-recommendations') {
            loads++;
            expect(r.url.queryParameters, {'limit': '3'});
            return json({
              'items': [
                {
                  'group': group(status),
                  'reasons': ['독서 관심사가 같아요'],
                },
              ],
            });
          }
          if (r.method == 'POST') {
            status = 'pending';
            return json({
              'id': 'r',
              'group_id': 'g',
              'senior_id': 'senior',
              'status': 'pending',
            }, 201);
          }
          expect(r.url.path, '/api/groups/g');
          return json(group(status));
        }),
      );
      final meetings = ApiMeetingRepository(api);
      addTearDown(meetings.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: Scaffold(
            body: GroupRecommendationsSection(
              repository: ApiGroupRecommendationsRepository(meetings),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('독서 관심사가 같아요'), findsOneWidget);
      await t.tap(find.text('동네 독서 모임'));
      await t.pumpAndSettle();
      expect(find.byType(ClubDetailPage), findsOneWidget);
      await t.tap(find.text('동호회 가입 신청하기'));
      await t.pumpAndSettle();
      expect(find.text('가입 승인 대기 중'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(loads, 2);
    },
  );

  testWidgets(
    'Chat requests recommendations only after confirmed profile save and stays in chat',
    (t) async {
      size(t);
      final profiles = LocalProfileRepository();
      final cards = LocalPersonalCardRepository(profiles);
      final controller = InterviewController(
        LocalInterviewRepository(profiles, cards, completedPreview: true),
        MemoryInterviewStore(),
      );
      addTearDown(controller.dispose);
      final recs = Recommendations();
      ProfileData? saved;
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: InterviewPage(
            controller: controller,
            profiles: profiles,
            cards: cards,
            recommendations: recs,
            onProfileSaved: (p) => saved = p,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(recs.loads, 0);
      await t.tap(find.text('정리한 프로필 확인'));
      await t.pumpAndSettle();
      await t.tap(find.text('명함 미리보기'));
      await t.pumpAndSettle();
      expect(recs.loads, 0);
      await t.tap(find.text('프로필과 명함 저장'));
      await t.pumpAndSettle();
      expect(saved, isNotNull);
      expect(recs.loads, 1);
      expect(find.byType(InterviewPage), findsOneWidget);
      await t.scrollUntilVisible(
        find.text('동네 독서 모임'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('관심사가 같아요'), findsOneWidget);
      expect(find.text('내 프로필로 돌아가기'), findsOneWidget);
    },
  );
}
