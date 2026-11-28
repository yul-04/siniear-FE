import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/meetings/meeting_data.dart';
import 'package:siniear_fe/features/meetings/meeting_repository.dart';
import 'package:siniear_fe/features/meetings/meeting_controller.dart';
import 'package:siniear_fe/features/meetings/meeting_detail_page.dart';
import 'package:siniear_fe/features/meetings/meeting_registration_panel.dart';
import 'package:siniear_fe/app.dart';

class ControlledMeetingRepository extends InMemoryMeetingRepository {
  Completer<MeetingSnapshot> registration = Completer();
  Completer<MeetingSnapshot> cancellation = Completer();
  int registrations = 0;
  int cancellations = 0;
  @override
  Future<MeetingSnapshot> register(MeetingDetail meeting) {
    registrations++;
    return registration.future;
  }

  @override
  Future<MeetingSnapshot> cancel(MeetingDetail meeting) {
    cancellations++;
    return cancellation.future;
  }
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
  void screen(
    WidgetTester tester, {
    Size size = const Size(400, 1488),
    double bottom = 0,
  }) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = FakeViewPadding(top: 32, bottom: bottom);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
  }

  Widget detailApp({
    MeetingRepository? repository,
    MeetingDetail meeting = MeetingDetail.sample,
  }) => MaterialApp(
    theme: SiniearTheme.light,
    debugShowCheckedModeBanner: false,
    home: MeetingDetailPage(meeting: meeting, repository: repository),
  );
  Future<void> see(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        300,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 100,
      );
    } else {
      await tester.ensureVisible(target);
    }
    await tester.pumpAndSettle();
  }

  Future<void> capture(WidgetTester tester, GlobalKey key, String path) async {
    if (!const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) return;
    await tester.runAsync(() async {
      final image =
          await (key.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory('build').create(recursive: true);
      await File(path).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  for (final (state, action, file) in [
    (MeetingRegistration.notRegistered, '참가 신청', 'meeting_detail_preview'),
    (MeetingRegistration.confirmed, '참가 취소', 'meeting_confirmed_preview'),
    (MeetingRegistration.canceled, '참가 신청', 'meeting_canceled_preview'),
  ]) {
    testWidgets('Detail renders shared layout for ${state.name}', (
      tester,
    ) async {
      screen(tester);
      final key = GlobalKey();
      final repo = InMemoryMeetingRepository(
        initial: [
          MeetingSnapshot.initial(
            MeetingDetail.sample,
          ).copy(registration: state),
        ],
      );
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: detailApp(repository: repo),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(action), findsOneWidget);
      final panel = find.byType(MeetingRegistrationPanel);
      expect(
        find.descendant(of: panel, matching: find.byType(Text)),
        findsOneWidget,
      );
      expect(tester.getSize(panel).height, 56);
      expect(find.text('댓글 2'), findsOneWidget);
      expect(find.text('6명 참여 · 2자리 남았어요'), findsOneWidget);
      expect(find.byType(SvgPicture), findsNWidgets(11));
      for (final element in find.byType(SvgPicture).evaluate()) {
        final icon = element.widget as SvgPicture;
        expect(
          tester.getSize(find.byWidget(icon)),
          Size(icon.width!, icon.height!),
        );
      }
      await capture(tester, key, 'build/$file.png');
      expect(
        tester.getTopLeft(find.byType(MeetingRegistrationPanel)).dy,
        greaterThan(tester.getTopLeft(find.text('댓글 2')).dy),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Register, retain, confirm cancellation and register again update capacity once',
    (tester) async {
      screen(tester);
      final key = GlobalKey();
      final repo = InMemoryMeetingRepository();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: detailApp(repository: repo),
        ),
      );
      await tester.pumpAndSettle();
      await see(tester, find.text('참가 신청'));
      await tester.tap(find.text('참가 신청'));
      await tester.pumpAndSettle();
      expect(find.text('참가 취소'), findsOneWidget);
      expect(find.text('7명 참여 · 1자리 남았어요'), findsOneWidget);
      await tester.tap(find.text('참가 취소'));
      await tester.pumpAndSettle();
      expect(find.byType(MeetingCancelDialog), findsOneWidget);
      await capture(tester, key, 'build/meeting_cancel_confirmation.png');
      await tester.tap(find.text('신청 유지하기'));
      await tester.pumpAndSettle();
      expect(
        repo.read(MeetingDetail.sample).registration,
        MeetingRegistration.confirmed,
      );
      await tester.tap(find.text('참가 취소'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(MeetingCancelDialog),
          matching: find.text('참가 신청 취소'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('참가 신청'), findsOneWidget);
      expect(find.text('잔여 정원 확인 후 신청이 확정돼요.'), findsNothing);
      expect(find.text('6명 참여 · 2자리 남았어요'), findsOneWidget);
      expect(find.text('다시 신청'), findsNothing);
      expect(find.widgetWithText(FilledButton, '참가 신청'), findsOneWidget);
      await tester.tap(find.text('참가 신청'));
      await tester.pumpAndSettle();
      expect(repo.read(MeetingDetail.sample).participants, 7);
    },
  );

  testWidgets(
    'Pending request blocks duplicates, failure keeps prior state and retry waits for result',
    (tester) async {
      screen(tester);
      final repo = ControlledMeetingRepository();
      await tester.pumpWidget(detailApp(repository: repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('참가 신청'));
      await tester.pump();
      expect(find.text('신청 중…'), findsOneWidget);
      expect(find.text('참가 취소'), findsNothing);
      await tester.tap(find.text('신청 중…'));
      expect(repo.registrations, 1);
      repo.registration.completeError(
        const MeetingRequestException('신청하지 못했어요. 다시 시도해 주세요.'),
      );
      await tester.pumpAndSettle();
      expect(find.text('참가 신청'), findsOneWidget);
      expect(find.text('신청하지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
      repo.registration = Completer();
      await tester.tap(find.text('참가 신청'));
      await tester.pump();
      repo.registration.complete(
        MeetingSnapshot.initial(
          MeetingDetail.sample,
        ).copy(participants: 7, registration: MeetingRegistration.confirmed),
      );
      await tester.pumpAndSettle();
      expect(find.text('참가 취소'), findsOneWidget);
      await tester.tap(find.text('참가 취소'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(MeetingCancelDialog),
          matching: find.text('참가 신청 취소'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('취소 처리 중…'), findsOneWidget);
      expect(find.text('신청 취소됨'), findsNothing);
      repo.cancellation.completeError(
        const MeetingRequestException('취소하지 못했어요.'),
      );
      await tester.pumpAndSettle();
      expect(find.text('참가 취소'), findsOneWidget);
      expect(find.text('취소하지 못했어요.'), findsOneWidget);
      expect(find.text('7명 참여 · 1자리 남았어요'), findsOneWidget);
    },
  );

  testWidgets(
    'Comments support own edit, delete confirmation, new comments and threaded replies',
    (tester) async {
      screen(tester);
      final repo = InMemoryMeetingRepository();
      await tester.pumpWidget(detailApp(repository: repo));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('댓글 메뉴'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('수정'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('edit-comment-input')),
        '물도 챙겨 갈게요!',
      );
      await tester.tap(find.text('수정 저장'));
      await tester.pumpAndSettle();
      expect(find.text('물도 챙겨 갈게요!'), findsOneWidget);
      expect(find.textContaining('수정됨'), findsWidgets);
      await tester.tap(find.byTooltip('댓글 메뉴'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('삭제'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('유지하기'));
      await tester.pumpAndSettle();
      expect(find.text('물도 챙겨 갈게요!'), findsOneWidget);
      await tester.tap(find.byTooltip('댓글 메뉴'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('삭제'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('댓글 삭제'));
      await tester.pumpAndSettle();
      expect(find.text('물도 챙겨 갈게요!'), findsNothing);
      expect(find.text('댓글 1'), findsOneWidget);
      await tester.tap(find.text('댓글 추가…'));
      await tester.pumpAndSettle();
      final composer = find.byKey(const ValueKey('comment-input'));
      await tester.enterText(composer, '   ');
      await tester.tap(find.widgetWithText(FilledButton, '등록').last);
      await tester.pumpAndSettle();
      expect(find.text('내용을 입력해 주세요.'), findsOneWidget);
      await tester.enterText(composer, '내일 뵈어요!');
      await tester.tap(find.widgetWithText(FilledButton, '등록').last);
      await tester.pumpAndSettle();
      expect(find.text('내일 뵈어요!'), findsOneWidget);
      expect(find.text('댓글 2'), findsOneWidget);
      await tester.tap(find.text('답글 달기').first);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('reply-input')),
        '네, 감사합니다!',
      );
      await tester.tap(find.text('답글 등록'));
      await tester.pumpAndSettle();
      expect(find.text('네, 감사합니다!'), findsOneWidget);
      expect(find.text('댓글 3'), findsOneWidget);
      expect(
        repo
            .read(MeetingDetail.sample)
            .comments
            .where((comment) => comment.parentId == 'host-comment'),
        hasLength(1),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Explore preserves registration state across repeated detail visits from current home',
    (tester) async {
      screen(tester, size: const Size(400, 1040));
      final repo = InMemoryMeetingRepository();
      await tester.pumpWidget(SiniearApp(meetingRepository: repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('모임 찾기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('아침 공원 산책'));
      await tester.pumpAndSettle();
      await see(tester, find.text('참가 신청'));
      await tester.tap(find.text('참가 신청'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('아침 공원 산책'));
      await tester.pumpAndSettle();
      expect(find.text('7명 참여 · 1자리 남았어요'), findsOneWidget);
      await see(tester, find.text('참가 취소'));
      expect(find.text('참가 취소'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('도란도란 그림 교실'));
      await tester.pumpAndSettle();
      expect(find.text('도란도란 그림 교실'), findsOneWidget);
      expect(find.text('4명 참여 · 2자리 남았어요'), findsOneWidget);
      await see(tester, find.text('참가 신청'));
      expect(find.text('참가 신청'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Full meetings disable registration and repository enforces start and ownership restrictions',
    (tester) async {
      screen(tester);
      const full = MeetingDetail(
        id: 'full',
        title: '마감된 모임',
        category: '산책',
        when: '내일',
        location: '공원',
        participants: 2,
        capacity: 2,
      );
      await tester.pumpWidget(detailApp(meeting: full));
      await tester.pumpAndSettle();
      expect(find.text('모집이 마감됐어요'), findsNothing);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, '참가 신청'))
            .onPressed,
        isNull,
      );
      final repo = InMemoryMeetingRepository();
      await expectLater(
        repo.register(full),
        throwsA(isA<MeetingRequestException>()),
      );
      const started = MeetingDetail(
        id: 'started',
        title: '시작된 모임',
        category: '산책',
        when: '오늘',
        location: '공원',
        participants: 1,
        capacity: 8,
        isStarted: true,
      );
      await expectLater(
        repo.register(started),
        throwsA(isA<MeetingRequestException>()),
      );
      await expectLater(
        repo.saveComment(MeetingDetail.sample, '남의 댓글 수정', id: 'host-comment'),
        throwsA(isA<MeetingRequestException>()),
      );
      await expectLater(
        repo.deleteComment(MeetingDetail.sample, 'host-comment'),
        throwsA(isA<MeetingRequestException>()),
      );
    },
  );

  testWidgets(
    'Small screen at 2x text keeps registration and cancel dialog reachable',
    (tester) async {
      screen(tester, size: const Size(320, 800), bottom: 24);
      await tester.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const MeetingDetailPage(),
        ),
      );
      await tester.pumpAndSettle();
      await see(tester, find.text('참가 신청'));
      await tester.tap(find.text('참가 신청'));
      await tester.pumpAndSettle();
      await see(tester, find.text('참가 취소'));
      await tester.tap(find.text('참가 취소'));
      await tester.pumpAndSettle();
      await see(tester, find.text('신청 유지하기'));
      await tester.tap(find.text('신청 유지하기'));
      await tester.pumpAndSettle();
      expect(find.text('참가 취소'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'Concurrent comment and registration results preserve unrelated state',
    () async {
      final repo = ControlledMeetingRepository();
      final controller = MeetingController(repo, MeetingDetail.sample);
      final pending = controller.changeRegistration(cancel: false);
      expect(await controller.changeRegistration(cancel: false), isFalse);
      expect(await controller.saveComment('안녕하세요!'), isTrue);
      repo.registration.complete(
        MeetingSnapshot.initial(
          MeetingDetail.sample,
        ).copy(participants: 7, registration: MeetingRegistration.confirmed),
      );
      expect(await pending, isTrue);
      expect(
        controller.snapshot.comments.where(
          (comment) => comment.body == '안녕하세요!',
        ),
        hasLength(1),
      );
      expect(controller.snapshot.registration, MeetingRegistration.confirmed);
      controller.dispose();
    },
  );
}
