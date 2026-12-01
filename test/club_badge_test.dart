import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/api/api_config.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/features/explore/club_badge_page.dart';
import 'package:siniear_fe/features/explore/club_badge_repository.dart';
import 'package:siniear_fe/features/explore/club_badge_preview.dart';
import 'package:siniear_fe/features/explore/club_detail_page.dart';
import 'package:siniear_fe/features/explore/club_meetings_data.dart';
import 'package:siniear_fe/features/profile/group_card_repository.dart';
import 'package:siniear_fe/features/profile/profile_repository.dart';

const config = ApiConfig(
  origin: 'https://example.test',
  token: 'token',
  userId: 'u',
  seniorId: 's',
);
http.Response response(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
Map<String, dynamic> group({bool badge = false, String role = 'owner'}) => {
  'id': 'walking',
  'name': '동작구 걷기 동호회',
  'owner_id': 's',
  'my_membership_status': role,
  'badge_url': badge ? '/api/groups/walking/badge' : null,
};

class UnknownSave extends LocalClubBadgeRepository {
  @override
  Future<BadgeGroup> save(BadgeImage? selection) async =>
      throw const ApiException('응답 유실', uncertain: true);
}

void screen(WidgetTester t, [Size size = const Size(400, 1040)]) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 32);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPadding);
}

void main() {
  late Uint8List png;
  setUpAll(() async {
    png = (await rootBundle.load(
      'assets/cards/card-avatar.png',
    )).buffer.asUint8List();
    for (final (family, files) in [
      (
        'Noto Sans KR',
        [
          'NotoSansKR-Regular.otf',
          'NotoSansKR-Medium.otf',
          'NotoSansKR-Bold.otf',
        ],
      ),
      (
        'IBM Plex Sans KR',
        ['IBMPlexSansKR-Light.ttf', 'IBMPlexSansKR-Regular.ttf'],
      ),
    ]) {
      final loader = FontLoader(family);
      for (final file in files) {
        loader.addFont(rootBundle.load('assets/fonts/$file'));
      }
      await loader.load();
    }
  });
  for (final code in ['M23', 'M23-1', 'M23-2']) {
    testWidgets(
      '$code matches Figma geometry and uses the original badge assets',
      (t) async {
        screen(t);
        final key = GlobalKey();
        final repo = LocalClubBadgeRepository(registered: code == 'M23-2');
        await t.pumpWidget(
          MaterialApp(
            theme: SiniearTheme.light,
            debugShowCheckedModeBanner: false,
            home: RepaintBoundary(
              key: key,
              child: ClubBadgePage(
                repository: repo,
                initialSelection: code == 'M23-1' ? BadgeImage.preview() : null,
                now: () => DateTime(2026, 11, 27),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        await t.runAsync(
          () => precacheImage(
            const AssetImage('assets/cards/card-avatar.png'),
            t.element(find.byType(ClubBadgePage)),
          ),
        );
        await t.pumpAndSettle();
        expect(
          t.getTopLeft(find.byKey(const ValueKey('badge-upload-panel'))),
          const Offset(24, 256),
        );
        expect(
          t.getSize(find.byKey(const ValueKey('badge-upload-panel'))),
          const Size(352, 200),
        );
        expect(
          t.getTopLeft(find.byType(SiniearGroupCard)),
          const Offset(24, 576),
        );
        expect(t.getSize(find.byType(SiniearGroupCard)), const Size(352, 200));
        final card = t.widget<SiniearGroupCard>(find.byType(SiniearGroupCard));
        expect(card.badge != null, code != 'M23');
        expect(card.activityTitle, '회원');
        final sizes = t
            .widgetList<SvgPicture>(find.byType(SvgPicture))
            .map((w) => t.getSize(find.byWidget(w)));
        expect(sizes, contains(const Size(48, 48)));
        expect(sizes, contains(const Size(56, 56)));
        final button = t.widget<FilledButton>(
          find.widgetWithText(
            FilledButton,
            code == 'M23-2' ? '동호회로 돌아가기' : '배지 등록하기',
          ),
        );
        expect(button.onPressed != null, code != 'M23');
        expect(t.takeException(), isNull);
        if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
          await t.runAsync(() async {
            final boundary =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            await File(
              'build/${code.toLowerCase()}_preview.png',
            ).writeAsBytes(data!.buffer.asUint8List());
            image.dispose();
          });
        }
      },
    );
  }
  testWidgets(
    'Selection previews locally; save completes, and persisted removal requires confirmation',
    (t) async {
      screen(t);
      final repo = LocalClubBadgeRepository();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ClubBadgePage(
            repository: repo,
            pickImage: () async => BadgeImage.preview(),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('이미지 선택'));
      await t.pumpAndSettle();
      expect((await repo.load()).hasBadge, isFalse);
      await t.tap(find.text('이미지 삭제'));
      await t.pumpAndSettle();
      expect(find.text('아직 등록된 배지가 없어요'), findsOneWidget);
      await t.tap(find.text('이미지 선택'));
      await t.pumpAndSettle();
      await t.tap(find.text('배지 등록하기'));
      await t.pumpAndSettle();
      expect((await repo.load()).hasBadge, isTrue);
      expect(find.text('동호회로 돌아가기'), findsOneWidget);
      await t.tap(find.text('이미지 삭제'));
      await t.pumpAndSettle();
      await t.tap(find.text('취소'));
      await t.pumpAndSettle();
      expect((await repo.load()).hasBadge, isTrue);
      await t.tap(find.text('이미지 삭제'));
      await t.pumpAndSettle();
      await t.tap(find.text('삭제'));
      await t.pumpAndSettle();
      expect((await repo.load()).hasBadge, isFalse);
      expect(find.text('아직 등록된 배지가 없어요'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'An unknown save keeps the draft, blocks a repeat upload and never claims completion',
    (t) async {
      screen(t);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ClubBadgePage(
            repository: UnknownSave(),
            initialSelection: BadgeImage.preview(),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('배지 등록하기'));
      await t.pumpAndSettle();
      expect(find.text('동호회로 돌아가기'), findsNothing);
      expect(find.text('걷기동호회_배지.png'), findsOneWidget);
      expect(
        t
            .widget<FilledButton>(find.widgetWithText(FilledButton, '배지 등록하기'))
            .onPressed,
        isNull,
      );
      await t.scrollUntilVisible(
        find.text('현재 배지 확인'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(find.text('현재 배지 확인'));
      await t.pumpAndSettle();
      await t.tap(find.text('취소'));
      await t.pumpAndSettle();
      expect(find.text('걷기동호회_배지.png'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  test(
    'API uploads multipart then attaches only badge_id; a known upload is reused and removal sends null',
    () async {
      final calls = <http.Request>[];
      var hasBadge = false, fail = true;
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          calls.add(r);
          expect(r.headers['Authorization'], 'Bearer token');
          if (r.method == 'GET') return response(group(badge: hasBadge));
          if (r.method == 'POST') {
            expect(r.url.path, '/api/group-badges');
            expect(
              r.headers['content-type'],
              startsWith('multipart/form-data;'),
            );
            final body = latin1.decode(r.bodyBytes);
            expect(body, contains('name="file"'));
            expect(body, contains('filename="badge.png"'));
            expect(body.toLowerCase(), contains('content-type: image/png'));
            return response({'badge_id': 'uploaded'}, 201);
          }
          expect(r.method, 'PATCH');
          expect(r.url.path, '/api/groups/walking');
          final body = jsonDecode(r.body) as Map;
          expect(body.keys, ['badge_id']);
          if (fail) {
            fail = false;
            return response({
              'error': {'code': 'INVALID', 'message': '다시 시도'},
            }, 422);
          }
          hasBadge = body['badge_id'] != null;
          return response(group(badge: hasBadge));
        }),
      );
      addTearDown(api.close);
      final repo = ApiClubBadgeRepository(api, 'walking');
      final image = BadgeImage(png, 'image/png', 'badge.png');
      await expectLater(repo.save(image), throwsA(isA<ApiException>()));
      expect((await repo.save(image)).hasBadge, isTrue);
      expect(calls.where((r) => r.method == 'POST'), hasLength(1));
      expect((await repo.save(null)).hasBadge, isFalse);
      expect(jsonDecode(calls.last.body), {'badge_id': null});
      expect(calls.where((r) => r.method == 'DELETE'), isEmpty);
    },
  );
  testWidgets(
    'A server validation rejection during removal keeps the registered badge and never claims deletion',
    (t) async {
      screen(t);
      final calls = <http.Request>[];
      final api = ApiClient(
        config,
        client: MockClient((request) async {
          calls.add(request);
          if (request.method == 'PATCH') {
            expect(request.url.path, '/api/groups/walking');
            expect(jsonDecode(request.body), {'badge_id': null});
            return response({
              'error': {
                'code': 'VALIDATION_ERROR',
                'message': '입력 필드와 형식을 다시 확인해 주세요.',
              },
            }, 422);
          }
          expect(request.method, 'GET');
          if (request.url.path == '/api/groups/walking/badge') {
            return http.Response.bytes(
              png,
              200,
              headers: {'content-type': 'image/jpeg'},
            );
          }
          if (request.url.path == '/api/me/memberships') {
            return response({'items': [], 'next_cursor': null});
          }
          expect(request.url.path, '/api/groups/walking');
          return response(group(badge: true));
        }),
      );
      addTearDown(api.close);
      final repo = ApiClubBadgeRepository(api, 'walking');
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ClubBadgePage(repository: repo, pickImage: () async => null),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('이미지 삭제'));
      await t.pumpAndSettle();
      await t.tap(find.text('삭제'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('입력 필드와 형식을 다시 확인해 주세요.'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('입력 필드와 형식을 다시 확인해 주세요.'), findsOneWidget);
      expect(find.text('배지를 삭제했어요.'), findsNothing);
      expect((await repo.load()).hasBadge, isTrue);
      expect(calls.where((request) => request.method == 'PATCH'), hasLength(1));
      expect(
        calls.where(
          (request) => request.method == 'POST' || request.method == 'DELETE',
        ),
        isEmpty,
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Non-owner is blocked before any image upload or preview request',
    (t) async {
      screen(t);
      final calls = <http.Request>[];
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          calls.add(r);
          return response(group(role: 'member'));
        }),
      );
      addTearDown(api.close);
      final repo = ApiClubBadgeRepository(api, 'walking');
      await expectLater(
        repo.save(BadgeImage(png, 'image/png', 'badge.png')),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 403)),
      );
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ClubBadgePage(repository: repo),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('이미지 선택'), findsNothing);
      expect(find.textContaining('관리 권한이 없어요'), findsOneWidget);
      expect(
        calls.every(
          (r) => r.method == 'GET' && r.url.path == '/api/groups/walking',
        ),
        isTrue,
      );
    },
  );
  test(
    'Current badge is read as authenticated bytes and local image validation rejects other formats',
    () async {
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          expect(r.url.path, '/api/groups/walking/badge');
          expect(r.headers['Authorization'], 'Bearer token');
          return http.Response.bytes(
            png,
            200,
            headers: {'content-type': 'image/jpeg'},
          );
        }),
      );
      addTearDown(api.close);
      final image = await ApiClubBadgeRepository(
        api,
        'walking',
      ).image(BadgeGroup(group(badge: true)));
      expect(image!.bytes, png);
      await expectLater(
        readBadgeImage(
          XFile.fromData(Uint8List.fromList([71, 73, 70]), name: 'bad.gif'),
        ),
        throwsA(isA<ApiException>()),
      );
    },
  );
  testWidgets(
    'M23 entry belongs only to the leader and the preview back action returns to its club',
    (t) async {
      screen(t);
      await t.pumpWidget(ClubBadgePreviewApp(stage: 'M23-2'));
      await t.pumpAndSettle();
      await t.tap(find.text('동호회로 돌아가기'));
      await t.pumpAndSettle();
      expect(find.byType(ClubDetailPage), findsOneWidget);
      expect(find.text('동호회 관리'), findsOneWidget);
      await t.tap(find.text('동호회 관리'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('동호회 뱃지 관리'));
      await t.tap(find.text('동호회 뱃지 관리'));
      await t.pumpAndSettle();
      expect(find.byType(ClubBadgePage), findsOneWidget);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ClubDetailPage(
            club: ClubMeetingsData.leaderSample.memberships.first,
            status: ClubDetailStatus.member,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('동호회 관리'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Badge controls remain usable at 320px with 2x text', (t) async {
    screen(t, const Size(320, 700));
    await t.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        builder: (_, child) => MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 700),
            textScaler: TextScaler.linear(2),
          ),
          child: child!,
        ),
        home: ClubBadgePage(
          repository: LocalClubBadgeRepository(),
          initialSelection: BadgeImage.preview(),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byType(SiniearGroupCard),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(t.takeException(), isNull);
  });
  test(
    'Preview uses the current membership card and only fetches an owner photo when public',
    () async {
      final sample = LocalGroupCardRepository.preview().cards.last;
      final calls = <String>[];
      final api = ApiClient(
        config,
        client: MockClient((r) async {
          calls.add(r.url.path);
          expect(r.headers['Authorization'], 'Bearer token');
          if (r.url.path == '/api/me/memberships') {
            return response({
              'items': [
                {
                  'id': 'other-membership',
                  'group_id': 'other',
                  'card_id': 'other-card',
                },
                {
                  'id': sample.membershipId,
                  'group_id': 'walking',
                  'card_id': sample.id,
                },
              ],
              'next_cursor': null,
            });
          }
          if (r.url.path == '/api/cards/${sample.id}') {
            return response(sample.values);
          }
          if (r.url.path == '/api/seniors/s') {
            return response({
              ...ProfileData.sample.values,
              'photo_id': 'owner-photo',
            });
          }
          if (r.url.path == '/api/me/profile-photos/owner-photo') {
            return http.Response.bytes(png, 200);
          }
          throw StateError('Unexpected ${r.url}');
        }),
      );
      addTearDown(api.close);
      final repo = ApiClubBadgeRepository(api, 'walking');
      final card = (await repo.card())!;
      expect(card.membershipId, sample.membershipId);
      expect(await repo.cardPhoto(card), isNull);
      expect(calls, hasLength(2));
      final withPhoto = GroupCardData({
        ...card.values,
        'visible_fields': ['photo_url'],
        'fields': {'photo_url': 'protected-image'},
      });
      expect(await repo.cardPhoto(withPhoto), png);
      expect(calls.last, '/api/me/profile-photos/owner-photo');
      expect(calls, isNot(contains('/api/cards/${sample.id}/photo')));
    },
  );
}
