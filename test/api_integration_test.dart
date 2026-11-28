import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/api/api_config.dart';
import 'package:siniear_fe/api/api_search_page.dart';
import 'package:siniear_fe/api/api_meeting_repository.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/explore/explore_page.dart';
import 'package:siniear_fe/features/home/member_home_page.dart';
import 'package:siniear_fe/features/meetings/meeting_comments.dart';
import 'package:siniear_fe/features/meetings/meeting_controller.dart';
import 'package:siniear_fe/features/meetings/meeting_create_page.dart';
import 'package:siniear_fe/features/meetings/meeting_data.dart';
import 'package:siniear_fe/features/meetings/meeting_detail_page.dart';
import 'package:siniear_fe/features/meetings/meeting_draft.dart';
import 'package:siniear_fe/app.dart';

ApiConfig config([String account = 'member']) => ApiConfig(
  origin: 'https://example.test/api',
  userId: ApiConfig.accounts[account]!.$1,
  seniorId: ApiConfig.accounts[account]!.$2,
  token: 'dev:${ApiConfig.accounts[account]!.$1}',
  account: account,
);
http.Response jsonResponse(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

class Backend {
  Backend() {
    final fixture =
        jsonDecode(
              File('test/fixtures/gcp_community_get.json').readAsStringSync(),
            )
            as Map;
    groups = List<Map<String, dynamic>>.from(
      (fixture['groups'] as Map)['items'] as List,
    );
    meetings = List<Map<String, dynamic>>.from(
      (fixture['meetings'] as Map)['items'] as List,
    );
    registrations = List<Map<String, dynamic>>.from(
      (fixture['registrations'] as Map)['items'] as List,
    );
  }
  late List<Map<String, dynamic>> groups, meetings, registrations;
  final List<http.Request> requests = [];
  bool authError = false;
  bool loseRegistrationResponse = false;
  bool conflict = false;
  bool failCreation = false;
  final Map<String, Map<String, dynamic>> operations = {};
  Future<http.Response> handle(http.Request request) async {
    requests.add(request);
    final path = request.url.path;
    if (authError) {
      return jsonResponse({
        'error': {
          'code': 'AUTH_REQUIRED',
          'message': '인증 계정을 확인해 주세요.',
          'request_id': 'test-request',
        },
      }, 401);
    }
    final owner =
        request.headers['Authorization'] ==
        'Bearer dev:${ApiConfig.accounts['owner']!.$1}';
    if (request.method == 'GET') {
      if (path.startsWith('/api/search/')) {
        final rows = path.endsWith('/groups')
            ? groups
            : meetings.where((m) => m['group_id'] == null).toList();
        return jsonResponse({
          'items': rows,
          'next_cursor': null,
          'total_count': rows.length,
          'regions': [
            {'region_code': '11110', 'name': '서울특별시 종로구'},
          ],
        });
      }

      if (path == '/api/me/cards') {
        return jsonResponse({'items': [], 'next_cursor': null});
      }
      if (path.startsWith('/api/seniors/') &&
          !path.endsWith('/registrations')) {
        return jsonResponse({
          'id': path.split('/').last,
          'version': 1,
          'nickname': '테스트 회원',
          'region_code': '11110',
          'avatar_key': 'default',
        });
      }
      if (path == '/api/groups') {
        // The newer group contract includes the current account's membership.
        return jsonResponse({
          'items': [
            for (final g in groups)
              {
                ...g,
                'my_membership_status':
                    g['my_membership_status'] ?? (owner ? 'owner' : 'member'),
              },
          ],
          'next_cursor': null,
        });
      }
      if (path == '/api/meetings') {
        return jsonResponse({'items': meetings, 'next_cursor': null});
      }
      if (path.contains('/seniors/') && path.endsWith('/registrations')) {
        return jsonResponse({
          'items': owner ? [] : registrations,
          'next_cursor': null,
        });
      }
      if (path.startsWith('/api/meetings/') && path.endsWith('/comments')) {
        return jsonResponse({'items': [], 'next_cursor': null});
      }
      if (path.startsWith('/api/meetings/')) {
        return jsonResponse(
          meetings.firstWhere((row) => path.endsWith(row['id'] as String)),
        );
      }
    }
    if (request.method == 'POST' && path.endsWith('/registrations')) {
      expect(request.bodyBytes, isEmpty);
      final key = request.headers['Idempotency-Key']!;
      if (operations.containsKey(key)) {
        return jsonResponse(operations[key]!, 201);
      }
      final id = path.split('/')[3];
      final meeting = meetings.firstWhere((row) => row['id'] == id);
      final row = <String, dynamic>{
        'id': 'registration-created',
        'meeting_id': id,
        'senior_id': config().seniorId,
        'status': 'confirmed',
        'version': 1,
        'meeting': meeting,
      };
      registrations.removeWhere((entry) => entry['meeting_id'] == id);
      registrations.add(row);
      meeting['participant_count'] = (meeting['participant_count'] as int) + 1;
      operations[key] = row;
      if (loseRegistrationResponse) {
        loseRegistrationResponse = false;
        throw http.ClientException('lost after commit');
      }
      return jsonResponse(row, 201);
    }
    if (request.method == 'DELETE') {
      final row = registrations.firstWhere(
        (row) => path.endsWith(row['id'] as String),
      );
      if (conflict) {
        conflict = false;
        row['version'] = 2;
        return jsonResponse({
          'error': {'code': 'REGISTRATION_CHANGED', 'message': '신청 정보가 변경됐어요.'},
        }, 409);
      }
      expect(request.headers['If-Match'], '"${row['version']}"');
      row['status'] = 'canceled';
      row['version'] = (row['version'] as int) + 1;
      final meeting = meetings.firstWhere(
        (entry) => entry['id'] == row['meeting_id'],
      );
      meeting['participant_count'] = (meeting['participant_count'] as int) - 1;
      return http.Response('', 204);
    }
    if (request.method == 'POST' && path.endsWith('/meetings')) {
      if (failCreation) throw http.ClientException('unknown commit outcome');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final created = {
        ...meetings.last,
        ...body,
        'id': 'created-server-id',
        'owner_id': owner ? config('owner').seniorId : config().seniorId,
        'group_id': path.contains('/groups/') ? path.split('/')[3] : null,
        'region_code': body['region_code'] ?? '11110',
        'participant_count': 0,
        'status': 'recruiting',
      };
      meetings.add(created);
      return jsonResponse(created, 201);
    }
    throw StateError('Unexpected request: ${request.method} $path');
  }

  ApiMeetingRepository repo([String account = 'member']) =>
      ApiMeetingRepository(
        ApiClient(config(account), client: MockClient(handle)),
      );
}

void main() {
  setUpAll(() async {
    for (final (family, prefix) in [
      ('Pretendard', 'Pretendard'),
      ('Noto Sans KR', 'NotoSansKR'),
    ]) {
      final fonts = FontLoader(family);
      for (final weight in ['Regular', 'Medium', 'Bold']) {
        fonts.addFont(rootBundle.load('assets/fonts/$prefix-$weight.otf'));
      }
      await fonts.load();
    }
    final icons = FontLoader('MaterialIcons');
    icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  void screen(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 1040);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
  }

  Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
    if (!const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) return;
    await tester.runAsync(() async {
      final image =
          await (key.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('build/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<void> fillApiForm(WidgetTester tester) async {
    await tester.enterText(
      find.widgetWithText(SiniearTextField, '모임 이름'),
      '새 서버 연동 모임',
    );
    final singleDate = find.text('날짜').evaluate().isNotEmpty;
    for (final hour in ['10', '11', '9']) {
      if (!singleDate || hour != '11') {
        final date = find.widgetWithText(OutlinedButton, '날짜 선택').first;
        await tester.ensureVisible(date);
        await tester.tap(date);
        await tester.pumpAndSettle();
        await tester.tap(find.text('선택'));
        await tester.pumpAndSettle();
      }
      final time = find.widgetWithText(OutlinedButton, '시간 선택').first;
      await tester.ensureVisible(time);
      await tester.tap(time);
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(TimePickerDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.first, hour);
      await tester.enterText(fields.last, '00');
      await tester.tap(find.text('선택'));
      await tester.pumpAndSettle();
    }
    final place = find.widgetWithText(SiniearTextField, '모임 장소');
    await tester.ensureVisible(place);
    await tester.enterText(place, '가상 테스트 장소');
    final capacity = find.widgetWithText(OutlinedButton, '참가할 인원을 선택하세요');
    await tester.ensureVisible(capacity);
    await tester.tap(capacity);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('5명'),
      100,
      scrollable: find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.text('5명'));
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
  }

  test(
    'Reads supplied GCP schemas, account IDs and KST without sample fallback',
    () async {
      final backend = Backend();
      final repo = backend.repo();
      addTearDown(repo.dispose);
      await repo.refresh();
      expect(repo.meetings, hasLength(4));
      expect(repo.groups, hasLength(2));
      expect(
        repo.registrationHistory.where(
          (r) => r.registration == MeetingRegistration.confirmed,
        ),
        hasLength(1),
      );
      expect(repo.joinedClubs.managedClubs, isEmpty);
      expect(repo.meetings[1].startAt, DateTime(2026, 11, 23, 10));
      expect(repo.meetings.last.clubId, isNull);
      expect(
        repo.read(repo.meetings[1]).registration,
        MeetingRegistration.confirmed,
      );
      expect(repo.read(repo.meetings.first).comments, isEmpty);
      for (final request in backend.requests) {
        expect(request.url.path, isNot(contains('/api/api')));
        expect(
          request.headers['Authorization'],
          'Bearer dev:${ApiConfig.accounts['member']!.$1}',
        );
      }
      expect(
        backend.requests.any(
          (r) => r.url.path.contains('/seniors/${config().seniorId}/'),
        ),
        isTrue,
      );
      expect(apiTimestamp(DateTime(2030, 1, 1, 0, 30)), endsWith('+09:00'));
      expect(apiKoreaTime('2029-12-31T15:30:00Z'), DateTime(2030, 1, 1, 0, 30));
    },
  );
  test(
    'Pagination preserves cursor encoding and fails on HTML or looping pages',
    () async {
      var calls = 0;
      final api = ApiClient(
        config(),
        client: MockClient((request) async {
          calls++;
          if (calls == 1) {
            return jsonResponse({
              'items': [
                {'id': 1},
              ],
              'next_cursor': 'a+b/=x',
            });
          }
          expect(request.url.queryParameters['cursor'], 'a+b/=x');
          return jsonResponse({
            'items': [
              {'id': 2},
            ],
            'next_cursor': null,
          });
        }),
      );
      addTearDown(api.close);
      expect(
        await api.all('meetings', query: {'region_code': '11110'}),
        hasLength(2),
      );
      final html = ApiClient(
        config(),
        client: MockClient(
          (_) async => http.Response('<html>gateway</html>', 502),
        ),
      );
      addTearDown(html.close);
      await expectLater(
        html.all('meetings'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 502)),
      );
      final loop = ApiClient(
        config(),
        client: MockClient(
          (_) async => jsonResponse({'items': [], 'next_cursor': 'same'}),
        ),
      );
      addTearDown(loop.close);
      await expectLater(loop.all('meetings'), throwsA(isA<ApiException>()));
    },
  );
  test(
    'Registration retries reuse key after lost committed response and cancellation uses version',
    () async {
      final backend = Backend()..loseRegistrationResponse = true;
      final repo = backend.repo();
      addTearDown(repo.dispose);
      await repo.refresh();
      final meeting = repo.meetings.last;
      await expectLater(repo.register(meeting), throwsA(isA<ApiException>()));
      final result = await repo.register(meeting);
      expect(result.registration, MeetingRegistration.confirmed);
      expect(result.participants, 1);
      final posts = backend.requests.where((r) => r.method == 'POST').toList();
      expect(
        posts[0].headers['Idempotency-Key'],
        posts[1].headers['Idempotency-Key'],
      );
      expect(backend.operations, hasLength(1));
      final canceled = await repo.cancel(meeting);
      expect(canceled.registration, MeetingRegistration.canceled);
      expect(canceled.participants, 0);
      expect(
        repo.registrationHistory
            .singleWhere((row) => row.meeting.id == meeting.id)
            .registration,
        MeetingRegistration.canceled,
      );
      expect(
        backend.requests
            .firstWhere((r) => r.method == 'DELETE')
            .headers['If-Match'],
        '"1"',
      );
      await repo.register(meeting);
      expect(
        backend.requests
            .lastWhere((r) => r.method == 'POST')
            .headers['Idempotency-Key'],
        isNot(posts.first.headers['Idempotency-Key']),
      );
    },
  );
  test(
    '409 refreshes reviewed registration before a new explicit cancellation',
    () async {
      final backend = Backend()..conflict = true;
      final repo = backend.repo();
      addTearDown(repo.dispose);
      await repo.refresh();
      final controller = MeetingController(repo, repo.meetings[1]);
      addTearDown(controller.dispose);
      await Future<void>.delayed(Duration.zero);
      final ok = await controller.changeRegistration(cancel: true);
      expect(ok, isFalse);
      expect(controller.snapshot.registration, MeetingRegistration.confirmed);
      expect(backend.requests.where((r) => r.method == 'DELETE'), hasLength(1));
      expect(await controller.changeRegistration(cancel: true), isTrue);
      expect(
        backend.requests
            .lastWhere((r) => r.method == 'DELETE')
            .headers['If-Match'],
        '"2"',
      );
    },
  );
  test(
    'Creates independent and group schedules for owners and members with exact allowed fields',
    () async {
      final backend = Backend();
      final repo = backend.repo('owner');
      addTearDown(repo.dispose);
      await repo.refresh();
      MeetingDraft draft([String? club]) => MeetingDraft(
        title: '새 서버 모임',
        startAt: DateTime(2030, 1, 2, 10),
        endAt: DateTime(2030, 1, 2, 11),
        deadlineAt: DateTime(2030, 1, 2, 9),
        location: '공원',
        capacity: 5,
        district: config().regionLabel,
        clubId: club,
      );
      final created = await repo.create(draft());
      expect(created.meeting.id, 'created-server-id');
      final independent = jsonDecode(backend.requests.last.body) as Map;
      expect(independent.keys.toSet(), {
        'title',
        'description',
        'starts_at',
        'ends_at',
        'registration_closes_at',
        'location',
        'capacity',
        'region_code',
      });
      expect(independent['starts_at'], endsWith('+09:00'));
      expect(independent['region_code'], '11110');
      final groupId = repo.joinedClubs.managedClubs.first.id;
      await repo.create(draft(groupId));
      final groupBody = jsonDecode(backend.requests.last.body) as Map;
      expect(groupBody.containsKey('region_code'), isFalse);
      expect(groupBody.containsKey('owner_id'), isFalse);
      final memberRepo = backend.repo();
      addTearDown(memberRepo.dispose);
      await memberRepo.refresh();
      await memberRepo.create(draft(groupId));
      expect(backend.requests.last.url.path, '/api/groups/$groupId/meetings');
    },
  );
  testWidgets(
    'API navigation shows real IDs, existing confirmation and no fabricated meeting comments',
    (tester) async {
      screen(tester);
      final backend = Backend();
      final repo = backend.repo();
      addTearDown(repo.dispose);
      await tester.pumpWidget(SiniearApp(meetingRepository: repo));
      await tester.pumpAndSettle();
      expect(find.byType(MemberHomePage), findsOneWidget);
      expect(find.text('아침 공원 산책'), findsNothing);
      await tester.tap(find.text('모임'));
      await tester.pumpAndSettle();
      expect(find.text('내 모임 및 일정'), findsOneWidget);
      expect(find.byType(ExplorePage), findsNothing);
      await tester.tap(find.text('모임 찾기'));
      await tester.pumpAndSettle();
      expect(find.byType(ApiSearchPage), findsOneWidget);
      expect(find.text('검색 결과 1개'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(SiniearFilterRow)).dy,
        lessThan(tester.getTopLeft(find.byType(TextField)).dy),
      );
      await tester.tap(find.widgetWithText(OutlinedButton, '산책'));
      await tester.pumpAndSettle();
      expect(backend.requests.last.url.path, '/api/search/meetings');
      expect(backend.requests.last.url.queryParameters['category'], 'walk');
      await tester.tap(find.widgetWithText(OutlinedButton, '동호회'));
      await tester.pumpAndSettle();
      expect(find.byType(ExplorePage), findsOneWidget);
      expect(find.text('가입 동호회 모임 보기'), findsNothing);
      final title = find.text('[테스트] 참가 신청 가능한 산책');
      await tester.ensureVisible(title);
      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(find.byType(MeetingDetailPage), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, '참가 취소'), findsOneWidget);
      expect(find.byType(MeetingComments), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    '401 is an error with retry, never an empty or sample meeting list',
    (tester) async {
      screen(tester);
      final backend = Backend()..authError = true;
      final repo = backend.repo();
      addTearDown(repo.dispose);
      await tester.pumpWidget(SiniearApp(meetingRepository: repo));
      await tester.pumpAndSettle();
      expect(find.text('인증 계정을 확인해 주세요.'), findsOneWidget);
      expect(find.text('아침 공원 산책'), findsNothing);
      backend.authError = false;
      await tester.drag(find.byType(ListView).first, const Offset(0, 450));
      await tester.pumpAndSettle();
      expect(find.text('인증 계정을 확인해 주세요.'), findsNothing);
      expect(find.byType(MemberHomePage), findsOneWidget);
    },
  );
  testWidgets(
    'API form omits unsupported interest and blocks duplicate creation after unknown result',
    (tester) async {
      screen(tester);
      final backend = Backend()..failCreation = true;
      final repo = backend.repo();
      addTearDown(repo.dispose);
      await repo.refresh();
      await tester.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: MeetingCreatePage(
            repository: repo,
            district: config().regionLabel,
            initialDraft: MeetingDraft(
              title: '새 모임',
              startAt: DateTime(2030, 1, 2, 10),
              endAt: DateTime(2030, 1, 2, 11),
              deadlineAt: DateTime(2030, 1, 2, 9),
              location: '공원',
              capacity: 5,
              district: config().regionLabel,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('관심사'), findsNothing);
      await tester.tap(find.text('번개모임 게시하기'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, '번개모임 게시하기'),
            )
            .onPressed,
        isNull,
      );
      expect(backend.requests.where((r) => r.method == 'POST'), hasLength(1));
      expect(repo.createdMeetings, isEmpty);
    },
  );
  testWidgets('Owner selects 16 and posts 17 to the selected API group', (
    tester,
  ) async {
    screen(tester);
    final backend = Backend();
    final repo = backend.repo('owner');
    addTearDown(repo.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: SiniearApp(meetingRepository: repo),
      ),
    );
    await tester.pumpAndSettle();
    await capture(tester, key, 'api_home_preview');
    await tester.tap(find.text('모임 찾기'));
    await tester.pumpAndSettle();
    await capture(tester, key, 'api_explore_preview');
    await tester.tap(find.widgetWithText(OutlinedButton, '동호회'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('＋ 동호회 모임 만들기'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('＋ 동호회 모임 만들기'));
    await tester.pumpAndSettle();
    expect(find.text('가입한 동호회 2개'), findsOneWidget);
    await tester.tap(find.text('선택한 동호회로 계속'));
    await tester.pumpAndSettle();
    expect(find.text('이 동호회의 일정으로 게시돼요.'), findsOneWidget);
    expect(find.text('관심사'), findsNothing);
    await fillApiForm(tester);
    await tester.tap(find.text('동호회에 모임 게시하기'));
    await tester.pumpAndSettle();
    expect(find.byType(ExplorePage), findsOneWidget);
    expect(find.text('새 서버 연동 모임'), findsOneWidget);
    final post = backend.requests.singleWhere(
      (request) => request.method == 'POST',
    );
    expect(post.url.path, '/api/groups/${backend.groups.first['id']}/meetings');
    expect((jsonDecode(post.body) as Map).containsKey('region_code'), isFalse);
    await tester.tap(find.widgetWithText(OutlinedButton, '번개모임'));
    await tester.pumpAndSettle();
    expect(find.text('새 서버 연동 모임'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Independent creation returns server detail and refreshes the lightning list',
    (tester) async {
      screen(tester);
      final backend = Backend();
      final repo = backend.repo();
      addTearDown(repo.dispose);
      await tester.pumpWidget(SiniearApp(meetingRepository: repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('모임 찾기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('＋ 번개모임 만들기'));
      await tester.pumpAndSettle();
      await fillApiForm(tester);
      await tester.tap(find.text('번개모임 게시하기'));
      await tester.pumpAndSettle();
      expect(find.byType(MeetingDetailPage), findsOneWidget);
      expect(find.text('새 서버 연동 모임'), findsOneWidget);
      expect(repo.createdMeetings.single.meeting.id, 'created-server-id');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('검색 결과 2개'), findsOneWidget);
      expect(find.text('새 서버 연동 모임'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
