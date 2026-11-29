import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/meetings/meeting_data.dart';
import 'package:siniear_fe/features/meetings/meeting_repository.dart';
import 'package:siniear_fe/features/meetings/my_meetings_page.dart';

MeetingSnapshot meeting(
  String id,
  DateTime start, {
  String? title,
  String? status,
  MeetingRegistration registration = MeetingRegistration.confirmed,
}) => MeetingSnapshot(
  meeting: MeetingDetail(
    id: id,
    title: title ?? id,
    category: '산책',
    when: '일정',
    location: id == 'recent' ? '보라매공원 정문 앞' : '보라매공원 산책길',
    participants: 2,
    capacity: 8,
    clubId: 'walking',
    clubName: '동작구 걷기 동호회',
    startAt: start,
    endAt: start.add(const Duration(hours: 1)),
    status: status,
  ),
  participants: 2,
  registration: registration,
);

void screen(WidgetTester t, [Size size = const Size(400, 1040)]) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 32);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPadding);
}

void main() {
  setUpAll(() async {
    for (final (family, prefix) in [
      ('Pretendard', 'Pretendard'),
      ('Noto Sans KR', 'NotoSansKR'),
    ]) {
      final loader = FontLoader(family);
      for (final weight in ['Regular', 'Medium', 'Bold']) {
        loader.addFont(rootBundle.load('assets/fonts/$prefix-$weight.otf'));
      }
      await loader.load();
    }
  });

  testWidgets(
    'M01 past meeting review buttons match the new layout and completed state stays disabled',
    (t) async {
      screen(t);
      final recent = meeting(
        'recent',
        DateTime(2026, 11, 28, 16),
        title: '함께 걷는 동네 한 바퀴',
      );
      final old = meeting('old', DateTime(2026, 11, 21, 10), title: '가을 공원 산책');
      final repo = InMemoryMeetingRepository(initial: [old, recent]);
      final key = GlobalKey();
      final actions = <String>[];
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: RepaintBoundary(
            key: key,
            child: MyMeetingsPage(
              repository: repo,
              today: DateTime(2026, 11, 29),
              initialTab: MyMeetingTab.past,
              reviewedMeetingIds: const {'old'},
              onWriteReview: (item) => actions.add(item.id),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final card = find.byKey(const ValueKey('meeting-history-recent'));
      final action = find.byKey(const ValueKey('meeting-review-recent'));
      final oldCard = find.byKey(const ValueKey('meeting-history-old'));
      final done = find.byKey(const ValueKey('meeting-review-old'));
      expect(t.getTopLeft(card), const Offset(24, 288));
      expect(t.getSize(card), const Size(352, 160));
      expect(t.getTopLeft(action), const Offset(24, 456));
      expect(t.getSize(action), const Size(352, 56));
      expect(t.getTopLeft(oldCard), const Offset(24, 528));
      expect(t.getTopLeft(done), const Offset(24, 696));
      expect(t.getSize(done), const Size(352, 56));
      expect(find.text('동작구 걷기 동호회 | 종료'), findsNWidgets(2));
      expect(find.text('2026년 11월 28일 오후 4시'), findsOneWidget);
      expect(find.text('지난 모임 일정'), findsNothing);
      final disabled = t.widget<Semantics>(
        find.descendant(of: done, matching: find.byType(Semantics)).first,
      );
      expect(disabled.properties.enabled, isFalse);
      if (const bool.fromEnvironment('M01_REVIEW_CAPTURE')) {
        await t.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          try {
            final data = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            await File(
              'build/m01-review-button.png',
            ).writeAsBytes(data.buffer.asUint8List());
          } finally {
            image.dispose();
          }
        });
      }
      await t.tap(action);
      await t.pumpAndSettle();
      expect(actions, ['recent']);
      await t.tap(done, warnIfMissed: false);
      await t.pumpAndSettle();
      expect(actions, ['recent']);
      expect(find.text('응원 후기 남기기'), findsOneWidget);
      expect(repo.registrationHistory, hasLength(2));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Review action only appears for confirmed past rows and a tap never marks it complete',
    (t) async {
      screen(t);
      final repo = InMemoryMeetingRepository(
        initial: [
          meeting('past', DateTime(2026, 11, 28, 10)),
          meeting('future', DateTime(2026, 11, 30, 10)),
          meeting(
            'canceled-meeting',
            DateTime(2026, 11, 28, 10),
            status: 'canceled',
          ),
          meeting(
            'canceled-registration',
            DateTime(2026, 11, 28, 10),
            registration: MeetingRegistration.canceled,
          ),
        ],
      );
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: MyMeetingsPage(repository: repo, today: DateTime(2026, 11, 29)),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('응원 후기 남기기'), findsNothing);
      await t.tap(find.text('취소됨'));
      await t.pumpAndSettle();
      expect(find.text('응원 후기 남기기'), findsNothing);
      await t.tap(find.text('지난 일정'));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('meeting-review-past')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('meeting-review-canceled-meeting')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('meeting-review-canceled-registration')),
        findsNothing,
      );
      await t.tap(find.text('응원 후기 남기기'));
      await t.pumpAndSettle();
      expect(find.text('응원 후기는 서버에 로그인한 뒤 사용할 수 있어요.'), findsOneWidget);
      expect(find.text('후기 작성 완료'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Review buttons remain reachable with large text on a narrow phone',
    (t) async {
      screen(t, const Size(320, 800));
      final repo = InMemoryMeetingRepository(
        initial: [
          meeting(
            'past',
            DateTime(2026, 11, 28, 10),
            title: '함께 걷고 이웃과 이야기를 나누는 모임',
          ),
        ],
      );
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: MyMeetingsPage(
            repository: repo,
            today: DateTime(2026, 11, 29),
            initialTab: MyMeetingTab.past,
          ),
        ),
      );
      await t.pumpAndSettle();
      final action = find.text('응원 후기 남기기');
      await t.scrollUntilVisible(
        action,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(action);
      await t.pumpAndSettle();
      expect(find.text('응원 후기는 서버에 로그인한 뒤 사용할 수 있어요.'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
