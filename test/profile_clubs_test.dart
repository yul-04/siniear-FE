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
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/features/profile/profile_page.dart';
import 'package:siniear_fe/features/profile/profile_repository.dart';
import 'package:siniear_fe/features/explore/club_account_scope.dart';
import 'package:siniear_fe/features/explore/club_detail_page.dart';
import 'package:siniear_fe/features/explore/club_management_page.dart';
import 'package:siniear_fe/features/explore/club_meetings_data.dart';
import 'package:siniear_fe/features/meetings/meeting_repository.dart';

const clubs = ClubMeetingsData(
  memberships: [
    ClubMembership(
      id: 'walking',
      name: '동작구 걷기 동호회',
      filterLabel: '걷기 동호회',
      role: ClubRole.leader,
    ),
    ClubMembership(
      id: 'workshop',
      name: '우리동네 공작소',
      filterLabel: '공작소',
      interest: '목공',
    ),
  ],
  meetings: [],
);

void screen(WidgetTester t, [Size size = const Size(400, 1656)]) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 32);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPadding);
}

Widget app(
  MeetingRepository meetings, {
  Key? boundaryKey,
  bool large = false,
}) => MaterialApp(
  theme: SiniearTheme.light,
  builder: large
      ? (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        )
      : null,
  home: MeetingRepositoryScope(
    repository: meetings,
    child: ClubAccountScope(
      data: clubs,
      child: RepaintBoundary(
        key: boundaryKey,
        child: ProfilePage(
          repository: LocalProfileRepository(
            initial: ProfileData({
              ...ProfileData.sample.values,
              'nickname': '햇살산책',
              'card_name_mode': 'nickname',
              'age_band': '60대',
              'intro': '30년간 설비를 돌보며 쌓은 경험을\n이웃과 나누고, 목공을 배우고 싶어요',
              'experience': '설비 관리 30년\n기계 점검과 수리',
              'interests': ['목공', '스마트폰 사진'],
              'activity_goals': ['작은 생활용품 만들기', '경험 나누기'],
            }),
          ),
          groupCardHelp: '우리동네 공작소 (회원)',
        ),
      ),
    ),
  ),
);

Future<void> see(WidgetTester t, Finder target) async {
  await t.scrollUntilVisible(
    target,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await t.pumpAndSettle();
}

class Backend {
  bool fail = false, demoted = false;
  int applications = 0;
  final calls = <String>[];
  Map<String, dynamic> group(String id, String? membership) => {
    'id': id,
    'name': id,
    'description': '함께 활동해요',
    'status': 'active',
    'owner_id': membership == 'owner' ? 's' : 'other',
    'my_membership_status': membership,
    'region_code': '11590',
    'interests': ['산책'],
  };
  late final api = ApiClient(
    const ApiConfig(
      origin: 'https://example.test',
      userId: 'u',
      seniorId: 's',
      token: 'test',
    ),
    client: MockClient((request) async {
      expect(request.method, 'GET');
      calls.add(request.url.path);
      Object value;
      if (request.url.path == '/api/groups') {
        if (fail) {
          return http.Response(
            jsonEncode({
              'error': {'message': '동호회 조회 실패'},
            }),
            503,
            headers: {'content-type': 'application/json'},
          );
        }
        value = {
          'items': [
            group('owner-club', 'owner'),
            group('member-club', 'member'),
            group('pending-club', 'pending'),
            group('public-club', null),
          ],
          'next_cursor': null,
        };
      } else if (request.url.path == '/api/groups/owner-club') {
        value = group('owner-club', demoted ? 'member' : 'owner');
      } else if (request.url.path == '/api/groups/member-club') {
        value = group('member-club', 'member');
      } else {
        if (request.url.path.endsWith('/join-requests')) applications++;
        value = {'items': [], 'next_cursor': null};
      }
      return http.Response(
        jsonEncode(value),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
  );
  late final meetings = ApiMeetingRepository(api);
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('Noto Sans KR');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      loader.addFont(rootBundle.load('assets/fonts/NotoSansKR-$weight.otf'));
    }
    await loader.load();
  });

  testWidgets(
    'N01 matches the new two-row club section and opens owner management or member detail',
    (t) async {
      screen(t);
      final key = GlobalKey();
      final meetings = InMemoryMeetingRepository(
        memberships: () => clubs.memberships,
      );
      await t.pumpWidget(app(meetings, boundaryKey: key));
      await t.pumpAndSettle();
      expect(t.getTopLeft(find.text('동호회')).dy, 1304);
      final owner = find.byKey(const ValueKey('profile-club-walking'));
      final member = find.byKey(const ValueKey('profile-club-workshop'));
      expect(t.getTopLeft(owner), const Offset(24, 1352));
      expect(t.getSize(owner), const Size(352, 88));
      expect(t.getTopLeft(member), const Offset(24, 1456));
      expect(t.getSize(member), const Size(352, 88));
      expect(find.text('산책 (회장)'), findsOneWidget);
      expect(find.text('목공 (회원)'), findsOneWidget);
      for (final name in [
        'arrow',
        'person',
        'nav_home',
        'nav_people',
        'nav_cards',
        'nav_profile',
      ]) {
        expect(
          File('assets/icons/redesign/$name.svg').lengthSync(),
          greaterThan(0),
        );
      }
      for (final element in find.byType(SiniearRedesignSvg).evaluate()) {
        final widget = element.widget as SiniearRedesignSvg;
        expect(
          t.getSize(find.byElementPredicate((e) => identical(e, element))),
          Size(widget.icon.width, widget.icon.height),
        );
      }
      if (const bool.fromEnvironment('N01_CLUBS_CAPTURE')) {
        await t.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          try {
            final data = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            await File(
              'build/n01-clubs-review.png',
            ).writeAsBytes(data.buffer.asUint8List());
          } finally {
            image.dispose();
          }
        });
      }
      await t.tap(owner);
      await t.pumpAndSettle();
      expect(find.byType(ClubManagementPage), findsOneWidget);
      expect(find.text('동호회 관리'), findsOneWidget);
      await t.tap(find.widgetWithText(OutlinedButton, '내 프로필로 돌아가기'));
      await t.pumpAndSettle();
      expect(find.byType(ProfilePage), findsOneWidget);
      await see(t, member);
      await t.tap(member);
      await t.pumpAndSettle();
      expect(
        t.widget<ClubDetailPage>(find.byType(ClubDetailPage)).status,
        ClubDetailStatus.member,
      );
      expect(find.byType(ClubManagementPage), findsNothing);
      expect(find.text('동호회 관리'), findsNothing);
      await t.tap(find.text('내 프로필로 돌아가기'));
      await t.pumpAndSettle();
      expect(find.byType(ProfilePage), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  for (final demoted in [false, true]) {
    testWidgets(
      'API clubs exclude pending/public groups and recheck ownership ${demoted ? 'after demotion' : 'before management'}',
      (t) async {
        screen(t);
        final backend = Backend()..demoted = demoted;
        addTearDown(backend.meetings.dispose);
        await t.pumpWidget(app(backend.meetings));
        await t.pumpAndSettle();
        final owner = find.byKey(const ValueKey('profile-club-owner-club'));
        await see(t, owner);
        expect(find.text('pending-club'), findsNothing);
        expect(find.text('public-club'), findsNothing);
        expect(
          find.byKey(const ValueKey('profile-club-member-club')),
          findsOneWidget,
        );
        await t.tap(owner);
        await t.pumpAndSettle();
        expect(backend.calls, contains('/api/groups/owner-club'));
        expect(
          find.byType(ClubManagementPage),
          demoted ? findsNothing : findsOneWidget,
        );
        expect(
          find.byType(ClubDetailPage),
          demoted ? findsOneWidget : findsNothing,
        );
        expect(backend.applications, demoted ? 0 : 1);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Club load failure retries without using local examples and layout supports large text',
    (t) async {
      screen(t, const Size(320, 800));
      final backend = Backend()..fail = true;
      addTearDown(backend.meetings.dispose);
      await t.pumpWidget(app(backend.meetings, large: true));
      await t.pumpAndSettle();
      await see(t, find.text('동호회 다시 불러오기'));
      expect(find.text('동호회 조회 실패'), findsOneWidget);
      expect(find.text('동작구 걷기 동호회'), findsNothing);
      backend.fail = false;
      await t.tap(find.text('동호회 다시 불러오기'));
      await t.pumpAndSettle();
      await see(t, find.text('owner-club'));
      expect(find.text('동호회 조회 실패'), findsNothing);
      expect(find.text('owner-club'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
