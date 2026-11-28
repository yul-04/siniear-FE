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
import 'package:siniear_fe/api/api_meeting_repository.dart';
import 'package:siniear_fe/api/api_pages.dart';
import 'package:siniear_fe/api/api_search_page.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/explore/club_management_page.dart';
import 'package:siniear_fe/features/explore/club_meetings_data.dart';
import 'package:siniear_fe/features/explore/club_selection_page.dart';
import 'package:siniear_fe/features/explore/explore_page.dart';
import 'package:siniear_fe/features/explore/meeting_explore_controls.dart';
import 'package:siniear_fe/features/meetings/meeting_create_page.dart';

const config = ApiConfig(
  origin: 'https://example.test',
  userId: 'u',
  seniorId: 's',
  token: 'token',
);
Map<String, dynamic> group(
  String id,
  String membership, {
  String status = 'active',
}) => {
  'id': id,
  'owner_id': membership == 'owner' ? 's' : 'other',
  'name': '동호회 $id',
  'description': '함께해요',
  'region_code': '11590',
  'interests': ['산책'],
  'status': status,
  'my_membership_status': membership,
};
Map<String, dynamic> meeting(String id, String groupId) => {
  'id': id,
  'group_id': groupId,
  'owner_id': 'other',
  'title': '일정 $id',
  'description': '',
  'region_code': '11590',
  'status': 'recruiting',
  'location': '공원',
  'participant_count': 0,
  'capacity': 8,
  'starts_at': '2099-12-03T10:00:00+09:00',
  'ends_at': '2099-12-03T11:00:00+09:00',
  'registration_closes_at': '2099-12-03T09:00:00+09:00',
};
http.Response response(Object data, [int status = 200]) => http.Response(
  jsonEncode(data),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
ApiMeetingRepository repository(
  List<Map<String, dynamic>> groups,
  List<Map<String, dynamic>> meetings, {
  List<http.Request>? requests,
}) {
  final repo = ApiMeetingRepository(
    ApiClient(
      config,
      client: MockClient((r) async {
        requests?.add(r);
        if (r.url.path == '/api/groups') {
          return response({'items': groups, 'next_cursor': null});
        }
        if (r.url.path == '/api/meetings') {
          return response({'items': meetings, 'next_cursor': null});
        }
        if (r.url.path.startsWith('/api/search/')) {
          return response({
            'items': [],
            'next_cursor': null,
            'total_count': 0,
            'regions': [],
          });
        }
        if (r.url.path.endsWith('/registrations')) {
          return response({'items': [], 'next_cursor': null});
        }
        throw StateError('Unexpected request: ${r.method} ${r.url.path}');
      }),
    ),
  );
  addTearDown(repo.dispose);
  return repo;
}

void screen(WidgetTester t) {
  t.view.physicalSize = const Size(400, 1040);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

void main() {
  setUpAll(() async {
    final fonts = FontLoader('Noto Sans KR');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/NotoSansKR-$weight.otf'));
    }
    await fonts.load();
  });
  for (final (size, scale) in [
    (const Size(400, 1040), 1.0),
    (const Size(320, 800), 2.0),
  ]) {
    testWidgets(
      'Both API meeting tabs share header, equal-width tabs and search geometry at $size / $scale',
      (t) async {
        screen(t);
        t.view.physicalSize = size;
        final repo = repository([group('mine', 'member')], []);
        final boundaryKey = GlobalKey();
        await t.pumpWidget(
          RepaintBoundary(
            key: boundaryKey,
            child: MaterialApp(
              theme: SiniearTheme.light,
              debugShowCheckedModeBanner: false,
              builder: (c, child) => MediaQuery(
                data: MediaQuery.of(
                  c,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: ApiExplorePage(repository: repo),
            ),
          ),
        );
        await t.pumpAndSettle();
        Future<void> capture(String label) async {
          if (!const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW') ||
              scale != 1) {
            return;
          }
          await t.runAsync(() async {
            final boundary =
                boundaryKey.currentContext!.findRenderObject()
                    as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await File(
              'build/meeting-$label.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }

        final header = t.getRect(find.byType(MeetingExploreHeader));
        final tabs = t.getRect(find.byType(MeetingExploreTabs));
        final mine = t.getRect(find.widgetWithText(OutlinedButton, '내 모임'));
        final lightning = t.getRect(
          find.widgetWithText(OutlinedButton, '번개모임'),
        );
        final clubs = t.getRect(find.widgetWithText(OutlinedButton, '동호회'));
        await t.scrollUntilVisible(
          find.byType(MeetingExploreSearch),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        final search = t.getSize(find.byType(MeetingExploreSearch));
        await t.drag(find.byType(Scrollable).first, const Offset(0, 2000));
        await t.pumpAndSettle();
        expect(lightning.size, clubs.size);
        if (scale == 1) expect(lightning.size, const Size(168, 56));
        await capture('lightning');
        await t.ensureVisible(find.widgetWithText(OutlinedButton, '동호회'));
        await t.tap(find.widgetWithText(OutlinedButton, '동호회'));
        await t.pumpAndSettle();
        expect(t.getRect(find.byType(MeetingExploreHeader)), header);
        expect(t.getRect(find.byType(MeetingExploreTabs)), tabs);
        expect(t.getRect(find.widgetWithText(OutlinedButton, '내 모임')), mine);
        expect(
          t.getRect(find.widgetWithText(OutlinedButton, '번개모임')),
          lightning,
        );
        expect(t.getRect(find.widgetWithText(OutlinedButton, '동호회')), clubs);
        expect(find.byType(TextField), findsNothing);
        expect(find.text('가입 동호회 모임 보기'), findsNothing);
        await capture('clubs');
        await t.scrollUntilVisible(
          find.byType(MeetingExploreSearch),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(t.getSize(find.byType(MeetingExploreSearch)), search);
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'Club tab opens joined meetings directly; public club search opens only through search',
    (t) async {
      screen(t);
      final requests = <http.Request>[];
      final repo = repository([], [], requests: requests);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ApiExplorePage(repository: repo),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(OutlinedButton, '동호회'));
      await t.pumpAndSettle();
      expect(find.byType(ExplorePage), findsOneWidget);
      expect(find.text('아직 가입한 동호회가 없어요.'), findsOneWidget);
      expect(find.text('가입 동호회 모임 보기'), findsNothing);
      expect(find.text('동호회 검색'), findsNothing);
      expect(
        requests.where((r) => r.url.path == '/api/search/groups'),
        isEmpty,
      );
      await t.tap(find.text('다른 동호회 이름이나 관심사 검색'));
      await t.pumpAndSettle();
      expect(find.byType(ApiSearchPage), findsOneWidget);
      expect(find.text('동호회 검색'), findsOneWidget);
      expect(find.text('가입 동호회 모임 보기'), findsNothing);
      expect(
        requests.where((r) => r.url.path == '/api/search/groups'),
        hasLength(1),
      );
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byType(ExplorePage), findsOneWidget);
      expect(find.text('아직 가입한 동호회가 없어요.'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  test(
    'Joined list distinguishes members, owners, pending, strangers and closed groups',
    () {
      final repo = repository([], []);
      repo.groups = [
        group('owner', 'owner'),
        group('member', 'member'),
        group('pending', 'pending'),
        group('stranger', 'none'),
        group('closed', 'member', status: 'closed'),
      ];
      expect(repo.joinedClubs.approvedClubs.map((g) => g.id), [
        'owner',
        'member',
      ]);
      expect(
        repo.joinedClubs.memberships.last.status,
        ClubMembershipStatus.pending,
      );
      expect(repo.joinedClubs.approvedClubs.last.role, ClubRole.member);
      expect(repo.joinedClubs.managedClubs.map((g) => g.id), ['owner']);
    },
  );
  testWidgets(
    'First account with zero groups shows real empty state and can search or create a club',
    (t) async {
      screen(t);
      final repo = repository([], []);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ApiExplorePage(repository: repo, tab: ExploreTab.clubs),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('아직 가입한 동호회가 없어요.'), findsOneWidget);
      expect(find.text('＋ 동호회 모임 만들기'), findsNothing);
      expect(find.text('동작구 걷기 동호회'), findsNothing);
      await t.tap(find.text('다른 동호회 찾기'));
      await t.pumpAndSettle();
      expect(find.byType(ApiSearchPage), findsOneWidget);
      await t.ensureVisible(find.text('동호회 만들기'));
      await t.tap(find.text('동호회 만들기'));
      await t.pumpAndSettle();
      expect(find.byType(ClubManagementPage), findsOneWidget);
      expect(
        t
            .widgetList<TextFormField>(find.byType(TextFormField))
            .every((f) => f.controller!.text.isEmpty),
        isTrue,
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Regular member sees only joined schedules and can open the API meeting form',
    (t) async {
      screen(t);
      final repo = repository(
        [group('mine', 'member'), group('foreign', 'none')],
        [meeting('mine', 'mine'), meeting('foreign', 'foreign')],
      );
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ApiExplorePage(repository: repo, tab: ExploreTab.clubs),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('동호회 mine'), findsOneWidget);
      expect(find.text('동호회 foreign'), findsNothing);
      expect(find.text('일정 mine'), findsOneWidget);
      expect(find.text('일정 foreign'), findsNothing);
      await t.ensureVisible(find.text('＋ 동호회 모임 만들기'));
      await t.tap(find.text('＋ 동호회 모임 만들기'));
      await t.pumpAndSettle();
      expect(find.byType(ClubSelectionPage), findsOneWidget);
      expect(find.text('가입한 동호회 1개'), findsOneWidget);
      await t.tap(find.text('선택한 동호회로 계속'));
      await t.pumpAndSettle();
      final form = t.widget<MeetingCreatePage>(find.byType(MeetingCreatePage));
      expect(form.repository, same(repo));
      expect(form.clubId, 'mine');
      expect(find.text('이 동호회의 일정으로 게시돼요.'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Pending application shows approval guidance, hides private schedules and cannot create meetings',
    (t) async {
      screen(t);
      final repo = repository(
        [group('pending', 'pending')],
        [meeting('pending', 'pending')],
      );
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ApiExplorePage(repository: repo, tab: ExploreTab.clubs),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('가입 승인 후 동호회 모임을 볼 수 있어요.'), findsOneWidget);
      expect(find.text('일정 pending'), findsNothing);
      expect(find.text('＋ 동호회 모임 만들기'), findsNothing);
    },
  );
  testWidgets('Stale selected group returns to the joined groups filter', (
    t,
  ) async {
    screen(t);
    final repo = repository([], []);
    repo.groups = [group('mine', 'member'), group('foreign', 'none')];
    repo.meetings = [
      repo.decodeMeeting(meeting('mine', 'mine')),
      repo.decodeMeeting(meeting('foreign', 'foreign')),
    ];
    await t.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        home: Scaffold(
          body: ListView(
            children: [
              ApiClubContent(
                repository: repo,
                selectedId: 'foreign',
                onSelect: (_) {},
                onCreate: (_) {},
                onSearch: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('일정 mine'), findsOneWidget);
    expect(find.text('일정 foreign'), findsNothing);
  });
  test(
    'Join application updates cached membership and notifies without granting member access early',
    () async {
      var approved = false, changes = 0;
      final repo = ApiMeetingRepository(
        ApiClient(
          config,
          client: MockClient(
            (r) async => response({
              'id': 'request',
              'group_id': 'g',
              'senior_id': 's',
              'status': approved ? 'approved' : 'pending',
            }),
          ),
        ),
      );
      addTearDown(repo.dispose);
      repo.groups = [group('g', 'none')];
      repo.addListener(() => changes++);
      await repo.requestJoin('g');
      expect(repo.joinedClubs.approvedClubs, isEmpty);
      expect(
        repo.joinedClubs.memberships.single.status,
        ClubMembershipStatus.pending,
      );
      approved = true;
      await repo.requestJoin('g');
      expect(repo.joinedClubs.approvedClubs.single.role, ClubRole.member);
      expect(changes, 2);
    },
  );
  testWidgets(
    'API failure remains an error with retry instead of being presented as no memberships',
    (t) async {
      screen(t);
      final repo = ApiMeetingRepository(
        ApiClient(
          config,
          client: MockClient(
            (r) async => response({
              'error': {'message': '서버 연결 오류'},
            }, 503),
          ),
        ),
      );
      addTearDown(repo.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ApiExplorePage(repository: repo, tab: ExploreTab.clubs),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('서버 연결 오류'), findsOneWidget);
      expect(find.text('다시 불러오기'), findsOneWidget);
      expect(find.text('아직 가입한 동호회가 없어요.'), findsNothing);
    },
  );
}
