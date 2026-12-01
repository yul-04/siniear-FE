import 'dart:async';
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
import 'package:siniear_fe/features/explore/club_management_page.dart';
import 'package:siniear_fe/features/explore/club_management_preview.dart';
import 'package:siniear_fe/features/explore/club_management_repository.dart';
import 'package:siniear_fe/features/meetings/meeting_create_page.dart';

const config = ApiConfig(
  origin: 'https://example.test',
  token: 'test',
  userId: 'u',
  seniorId: 's',
);
Map<String, dynamic> group({
  String owner = 's',
  String role = 'owner',
  String status = 'active',
}) => {
  'id': 'walking',
  'owner_id': owner,
  'my_membership_status': role,
  'name': '동작구 걷기 동호회',
  'region_code': '11590',
  'description': '함께 걸어요',
  'interests': ['산책'],
  'status': status,
};
http.Response response(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
ApiClubManagementRepository repository(
  FutureOr<http.Response> Function(http.Request) handler, {
  ApiConfig Function()? configProvider,
}) {
  final api = ApiClient(
    config,
    client: MockClient((r) async => handler(r)),
    configProvider: configProvider,
  );
  addTearDown(api.close);
  return ApiClubManagementRepository(ApiMeetingRepository(api));
}

void screen(WidgetTester t, [Size size = const Size(400, 1040)]) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 32);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPadding);
}

class FailingReview extends LocalClubManagementRepository {
  int calls = 0;
  @override
  Future<ClubApplication> decide(
    String id,
    ClubApplication request,
    bool approve,
  ) async {
    calls++;
    throw const ApiException('승인 권한이 없어요.', status: 403);
  }
}

class DelayedReview extends LocalClubManagementRepository {
  final pending = Completer<ClubApplication>();
  int calls = 0;
  @override
  Future<ClubApplication> decide(
    String id,
    ClubApplication request,
    bool approve,
  ) {
    calls++;
    return pending.future;
  }
}

class UnknownCreate extends LocalClubManagementRepository {
  int calls = 0;
  @override
  Future<ManagedClub> create(Map<String, dynamic> fields) async {
    calls++;
    throw const ApiException('응답 유실', uncertain: true);
  }
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('Noto Sans KR');
    for (final name in ['Regular', 'Medium', 'Bold']) {
      loader.addFont(rootBundle.load('assets/fonts/NotoSansKR-$name.otf'));
    }
    await loader.load();
  });
  testWidgets(
    'blank create validates, creates a club, opens its first meeting and edits saved information',
    (t) async {
      screen(t);
      final repo = LocalClubManagementRepository();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ClubManagementPage(
            repository: repo,
            initialStage: ClubManagementStage.create,
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, '동호회 만들기'));
      await t.pumpAndSettle();
      expect(repo.created, isFalse);
      expect(find.text('동호회 이름을 입력해 주세요.'), findsOneWidget);
      await t.enterText(find.byType(TextFormField).at(0), '우리 동네 산책');
      await t.tap(find.byKey(const ValueKey('club-region-picker')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('서울 동작구'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await t.tap(find.text('서울 동작구'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField).at(2), '산책 / 건강');
      await t.enterText(find.byType(TextFormField).at(3), '함께 천천히 걸어요');
      await t.tap(find.widgetWithText(FilledButton, '동호회 만들기'));
      await t.pumpAndSettle();
      expect(repo.created, isTrue);
      expect(find.text('동호회 생성 완료'), findsOneWidget);
      expect(repo.group.regionCode, '11590');
      expect(repo.group.interests, ['산책', '건강']);
      await t.tap(find.text('첫 모임 만들기'));
      await t.pumpAndSettle();
      expect(find.byType(MeetingCreatePage), findsOneWidget);
      expect(t.takeException(), isNull);
      Navigator.pop(t.element(find.byType(MeetingCreatePage)));
      await t.pumpAndSettle();
      await t.tap(find.text('동호회 관리하기'));
      await t.pumpAndSettle();
      expect(find.text('대기 중인 신청 0건'), findsOneWidget);
      await t.tap(find.text('동호회 정보 수정'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField).at(0), '우리 동네 저녁 산책');
      await t.enterText(find.byType(TextFormField).at(3), '저녁에 함께 걸어요');
      await t.tap(find.text('변경 내용 저장'));
      await t.pumpAndSettle();
      expect(find.text('정보를 저장했어요'), findsOneWidget);
      expect(find.text('우리 동네 저녁 산책'), findsOneWidget);
      expect(repo.group.description, '저녁에 함께 걸어요');
    },
  );
  for (final code in clubManagementScreens.keys) {
    testWidgets('$code renders without overflow and captures its design', (
      t,
    ) async {
      screen(t);
      final key = GlobalKey();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          debugShowCheckedModeBanner: false,
          home: RepaintBoundary(
            key: key,
            child: localClubManagementPreview(code),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.byType(Scaffold), findsOneWidget);
      if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
        await t.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject() as RenderRepaintBoundary;
          final capture = await boundary.toImage();
          final bytes = await capture.toByteData(
            format: ui.ImageByteFormat.png,
          );
          final dir = Directory('build/club-management-preview');
          await dir.create(recursive: true);
          await File(
            '${dir.path}/$code.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          capture.dispose();
        });
      }
    });
  }
  testWidgets(
    'approve confirmation updates both tabs, then reject updates remaining applicants',
    (t) async {
      screen(t);
      await t.pumpWidget(ClubManagementPreviewApp(screen: 'M25'));
      await t.pumpAndSettle();
      await t.tap(find.text('승인').first);
      await t.pumpAndSettle();
      expect(find.text('회원으로 승인할까요?'), findsOneWidget);
      await t.tap(find.text('가입 승인').last);
      await t.pumpAndSettle();
      expect(find.text('대기 중 2'), findsOneWidget);
      expect(find.text('처리 완료 1'), findsOneWidget);
      await t.tap(find.text('처리 완료 1'));
      await t.pumpAndSettle();
      expect(find.text('느린걸음'), findsOneWidget);
      expect(find.text('승인'), findsOneWidget);
      expect(find.text('거절'), findsNothing);
      await t.tap(find.text('대기 중 2'));
      await t.pumpAndSettle();
      await t.tap(find.text('거절').first);
      await t.pumpAndSettle();
      await t.tap(find.text('가입 거절').last);
      await t.pumpAndSettle();
      expect(find.text('대기 중 1'), findsOneWidget);
      expect(find.text('처리 완료 2'), findsOneWidget);
    },
  );
  testWidgets(
    'failed review preserves pending application and shows no success',
    (t) async {
      screen(t);
      final repo = FailingReview();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ClubManagementPage(
            repository: repo,
            groupId: 'walking',
            initialStage: ClubManagementStage.approve,
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('가입 승인').last);
      await t.pumpAndSettle();
      expect(repo.calls, 1);
      expect(repo.requests.first.status, 'pending');
      expect(find.text('승인 권한이 없어요.'), findsOneWidget);
      expect(find.textContaining('가입을 승인했어요'), findsNothing);
    },
  );
  testWidgets('repeated confirmation sends only one pending mutation', (
    t,
  ) async {
    screen(t);
    final repo = DelayedReview();
    await t.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        home: ClubManagementPage(
          repository: repo,
          groupId: 'walking',
          initialStage: ClubManagementStage.approve,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('가입 승인').last);
    await t.pump();
    await t.tap(find.byType(FilledButton).last);
    await t.pump();
    expect(repo.calls, 1);
    repo.pending.complete(
      ClubApplication({
        ...repo.requests.first.values,
        'status': 'approved',
        'resolved_at': '2026-11-28T10:00:00+09:00',
      }),
    );
    await t.pumpAndSettle();
    expect(find.text('대기 중 2'), findsOneWidget);
  });
  testWidgets('unknown create does not allow blindly creating again', (
    t,
  ) async {
    screen(t);
    final repo = UnknownCreate();
    await t.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        home: ClubManagementPage(
          repository: repo,
          groupId: 'walking',
          initialStage: ClubManagementStage.create,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('동호회 만들기').last);
    await t.pumpAndSettle();
    expect(repo.calls, 1);
    expect(find.text('동호회 생성 완료'), findsNothing);
    expect(
      t.widget<FilledButton>(find.byType(FilledButton).last).onPressed,
      isNull,
    );
    expect(find.textContaining('중복 생성'), findsOneWidget);
  });
  testWidgets('M34 closes only on confirmation and M35 has no close action', (
    t,
  ) async {
    screen(t);
    await t.pumpWidget(ClubManagementPreviewApp(screen: 'M34'));
    await t.pumpAndSettle();
    await t.tap(find.text('동호회 종료하기'));
    await t.pumpAndSettle();
    expect(find.text('동호회 운영 종료'), findsOneWidget);
    await t.pumpWidget(
      ClubManagementPreviewApp(key: UniqueKey(), screen: 'M35'),
    );
    await t.pumpAndSettle();
    expect(find.text('동호회 종료하기'), findsNothing);
    expect(find.text('예정된 모임이 있어요'), findsOneWidget);
  });
  for (final code in ['M24', 'M25', 'M26', 'M30', 'M35']) {
    testWidgets('$code supports 320px and 2x text', (t) async {
      screen(t, const Size(320, 700));
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(
              c,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: localClubManagementPreview(code),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
  test('review uses owner checks and the exact status-only contract', () async {
    final sample = LocalClubManagementRepository().requests.first;
    final requests = <http.Request>[];
    final repo = repository((r) {
      requests.add(r);
      if (r.method == 'GET') return response(group());
      expect(jsonDecode(r.body), {'status': 'approved'});
      expect(r.url.path, '/api/groups/walking/join-requests/request-0');
      return response({
        ...sample.values,
        'status': 'approved',
        'resolved_at': '2026-11-28T10:00:00+09:00',
      });
    });
    expect((await repo.decide('walking', sample, true)).status, 'approved');
    expect(requests.map((r) => r.method), ['GET', 'PATCH']);
  });
  test('non-owner cannot edit, approve, or close', () async {
    var writes = 0;
    final repo = repository((r) {
      if (r.method != 'GET') writes++;
      return response(group(owner: 'other', role: 'member'));
    });
    await expectLater(
      repo.edit('walking', {'name': '수정'}),
      throwsA(isA<ApiException>()),
    );
    await expectLater(
      repo.decide(
        'walking',
        LocalClubManagementRepository().requests.first,
        true,
      ),
      throwsA(isA<ApiException>()),
    );
    await expectLater(repo.close('walking'), throwsA(isA<ApiException>()));
    expect(writes, 0);
  });
  test(
    'queue pages merge reviewed results without inventing application text',
    () async {
      final samples = LocalClubManagementRepository().requests;
      final repo = repository((r) {
        if (r.url.path.endsWith('/walking')) return response(group());
        if (r.method == 'PATCH') {
          return response({
            ...samples[0].values,
            'status': 'approved',
            'resolved_at': '2026-11-28T10:00:00+09:00',
          });
        }
        final index = r.url.queryParameters.containsKey('cursor') ? 2 : 1;
        return response({
          'items': [
            {...samples[index].values}..remove('message'),
          ],
          'next_cursor': index == 1 ? 'page2' : null,
        });
      });
      await repo.decide('walking', samples[0], true);
      final rows = await repo.applications('walking');
      expect(rows.length, 3);
      expect(
        rows
            .where((r) => r.status == 'pending')
            .every((r) => r.message.isEmpty),
        isTrue,
      );
    },
  );
  test('account switch during owner read prevents subsequent write', () async {
    var current = config, writes = 0;
    final repo = repository((r) {
      if (r.method == 'GET') {
        current = config.copyWith(userId: 'new', seniorId: 'new');
      } else {
        writes++;
      }
      return response(group());
    }, configProvider: () => current);
    await expectLater(
      repo.edit('walking', {'name': '수정'}),
      throwsA(isA<ApiException>()),
    );
    expect(writes, 0);
  });
  test('future group meetings block closing without sending PATCH', () async {
    var writes = 0;
    final repo = repository((r) {
      if (r.method != 'GET') writes++;
      if (r.url.path.endsWith('/walking')) return response(group());
      return response({
        'items': [
          {
            'id': 'm',
            'group_id': 'walking',
            'title': '예정된 산책',
            'description': '',
            'starts_at': '2099-12-03T16:00:00+09:00',
            'ends_at': '2099-12-03T17:00:00+09:00',
            'registration_closes_at': '2099-12-03T15:00:00+09:00',
            'location': '공원',
            'status': 'recruiting',
            'participant_count': 0,
            'capacity': 8,
            'owner_id': 's',
            'region_code': '11590',
          },
        ],
        'next_cursor': null,
      });
    });
    await expectLater(repo.close('walking'), throwsA(isA<ClubHasMeetings>()));
    expect(writes, 0);
  });
  test('close sends only closed status after refreshing schedules', () async {
    final repo = repository((r) {
      if (r.method == 'PATCH') {
        expect(jsonDecode(r.body), {'status': 'closed'});
        return response(group(status: 'closed'));
      }
      if (r.url.path.endsWith('/walking')) return response(group());
      return response({'items': [], 'next_cursor': null});
    });
    expect((await repo.close('walking')).closed, isTrue);
  });
}
