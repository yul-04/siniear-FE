import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/features/home/member_home_page.dart';
import 'package:siniear_fe/features/home/first_visit_home_page.dart';
import 'package:siniear_fe/features/meetings/meeting_data.dart';
import 'package:siniear_fe/features/meetings/meeting_repository.dart';
import 'package:siniear_fe/features/meetings/my_meetings_page.dart';
import 'package:siniear_fe/features/profile/profile_repository.dart';
import 'package:siniear_fe/features/profile/manual_profile_page.dart';
import 'package:siniear_fe/main.dart';

final _now = DateTime(2026, 11, 11, 12);
ProfileData profile() => ProfileData({
  ...ProfileData.sample.values,
  'nickname': '햇살산책',
  'card_name_mode': 'nickname',
  'intro': '고치는 손길로\n이웃을 잇는 사람',
  'age_band': '60대',
  'job_title': '설비 관리',
});
MeetingSnapshot row(
  String id,
  DateTime start, {
  MeetingRegistration registration = MeetingRegistration.confirmed,
  String status = 'recruiting',
}) => MeetingSnapshot(
  meeting: MeetingDetail(
    id: id,
    title: id == 'walk' ? '아침 공원 산책' : id,
    category: '번개모임',
    when: '11월 12일 (목) 오전 10시',
    location: '보라매공원 정문 앞',
    participants: 6,
    capacity: 8,
    startAt: start,
    status: status,
  ),
  participants: 6,
  registration: registration,
);

class FailingProfiles extends ProfileRepository {
  bool fail = true;
  @override
  Future<ProfileData> load() async {
    if (fail) throw const ApiException('프로필 조회 실패');
    return profile();
  }

  @override
  Future<ProfileData> save(ProfileData original, ProfileDraft draft) async =>
      original;
}

void screen(WidgetTester t, [Size size = const Size(400, 1040)]) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

void main() {
  setUpAll(() async {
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

  test(
    'Next meeting excludes canceled, past and unconfirmed rows and sorts ties',
    () {
      final future = _now.add(const Duration(days: 1));
      final rows = [
        row('later', future.add(const Duration(days: 2))),
        row('canceled', _now.add(const Duration(hours: 1)), status: 'canceled'),
        row(
          'completed',
          _now.add(const Duration(hours: 1)),
          status: 'completed',
        ),
        row(
          'withdrawn',
          _now.add(const Duration(hours: 1)),
          registration: MeetingRegistration.canceled,
        ),
        row(
          'unconfirmed',
          _now.add(const Duration(hours: 1)),
          registration: MeetingRegistration.notRegistered,
        ),
        row('past', _now.subtract(const Duration(hours: 1))),
        row('b', future),
        row('a', future, status: 'closed'),
      ];
      expect(nextHomeMeeting(rows, _now)!.id, 'a');
      expect(
        nextHomeMeeting(rows, future.add(const Duration(days: 4))),
        isNull,
      );
    },
  );

  testWidgets(
    'N00 matches Figma geometry and uses current card and native asset sizes',
    (t) async {
      screen(t);
      final key = GlobalKey();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(padding: const EdgeInsets.only(top: 32)),
            child: child!,
          ),
          home: RepaintBoundary(
            key: key,
            child: MemberHomePage(
              profiles: LocalProfileRepository(initial: profile()),
              meetings: InMemoryMeetingRepository(
                initial: [row('walk', DateTime(2026, 11, 12, 10))],
              ),
              now: () => _now,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.runAsync(
        () => precacheImage(
          const AssetImage('assets/cards/card-avatar.png'),
          t.element(find.byType(MemberHomePage)),
        ),
      );
      await t.pumpAndSettle();
      expect(t.getTopLeft(find.text('햇살산책님, 반가워요')).dy, 48);
      expect(t.getTopLeft(find.text('나의 두 번째 명함')).dy, 152);
      expect(
        t.getTopLeft(find.byKey(const ValueKey('home-personal-card'))),
        const Offset(24, 208),
      );
      expect(
        t.getSize(find.byType(SiniearPersonalCardFront)),
        const Size(352, 200),
      );
      expect(
        t.getTopLeft(find.byKey(const ValueKey('home-next-meeting'))).dy,
        568,
      );
      expect(
        t.getSize(find.byType(SiniearNextMeetingCard)),
        const Size(352, 176),
      );
      expect(t.getTopLeft(find.byType(SiniearProfileNavigation)).dy, 952);
      expect(find.byType(SvgPicture), findsNWidgets(7));
      for (final e in find.byType(SiniearRedesignSvg).evaluate()) {
        final icon = (e.widget as SiniearRedesignSvg).icon;
        expect(
          t.getSize(find.byWidget(e.widget)),
          Size(icon.width, icon.height),
        );
      }
      final avatar = find.byKey(const ValueKey('card-default-avatar'));
      expect(t.getSize(avatar), const Size(48, 48));
      expect(t.takeException(), isNull);
      if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
        await t.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'build/n00_preview.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    },
  );

  testWidgets(
    'Profile failure keeps meeting visible and can retry; meeting failure is not empty',
    (t) async {
      screen(t);
      final profiles = FailingProfiles();
      var failMeetings = false;
      final key = GlobalKey<NavigatorState>();
      await t.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          theme: SiniearTheme.light,
          home: MemberHomePage(
            profiles: profiles,
            meetings: InMemoryMeetingRepository(
              initial: [row('walk', _now.add(const Duration(days: 1)))],
            ),
            now: () => _now,
            refreshMeetings: () async {
              if (failMeetings) throw Exception('offline');
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('프로필 조회 실패'), findsOneWidget);
      expect(find.text('아침 공원 산책'), findsOneWidget);
      profiles.fail = false;
      await t.tap(find.text('다시 불러오기'));
      await t.pumpAndSettle();
      expect(find.byType(SiniearPersonalCardFront), findsOneWidget);
      failMeetings = true;
      await t.drag(find.byType(ListView), const Offset(0, 450));
      await t.pumpAndSettle();
      expect(find.text('다음 모임을 불러오지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-no-meeting')), findsNothing);
    },
  );

  testWidgets(
    'N00 is reached after profile save and navigation returns to it',
    (t) async {
      screen(t);
      await t.pumpWidget(
        const SiniearApp(showFirstVisitHome: true, nickname: '홍길동'),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('직접 작성하기'));
      await t.pumpAndSettle();
      expect(find.byType(ManualProfilePage), findsOneWidget);
      await t.enterText(
        find.widgetWithText(TextFormField, '닉네임을 입력해 주세요'),
        '이웃친구',
      );
      await t.tap(find.text('프로필 저장'));
      await t.pumpAndSettle();
      expect(find.byType(MemberHomePage), findsOneWidget);
      expect(find.byType(FirstVisitHomePage), findsNothing);
      expect(find.text('이웃친구님, 반가워요'), findsOneWidget);
      await t.tap(find.text('모임'));
      await t.pumpAndSettle();
      expect(find.byType(MyMeetingsPage), findsOneWidget);
      await t.tap(find.text('홈'));
      await t.pumpAndSettle();
      expect(find.byType(MemberHomePage), findsOneWidget);
    },
  );

  testWidgets('Empty schedule and navigation work at 320px and 2x text', (
    t,
  ) async {
    screen(t, const Size(320, 600));
    var opened = false;
    await t.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        routes: {
          '/explore': (_) {
            opened = true;
            return const Scaffold(body: Text('모임 탐색'));
          },
        },
        home: MemberHomePage(
          profiles: LocalProfileRepository(initial: profile()),
          meetings: InMemoryMeetingRepository(),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('모임 찾기'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('모임 찾기'));
    await t.pumpAndSettle();
    await t.tap(find.text('모임 찾기'));
    await t.pumpAndSettle();
    expect(opened, isTrue);
    expect(t.takeException(), isNull);
  });
}
