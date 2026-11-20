import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/explore/explore_data.dart';
import 'package:siniear_fe/features/explore/explore_page.dart';
import 'package:siniear_fe/features/explore/club_meetings_data.dart';
import 'package:siniear_fe/features/meetings/meeting_create_page.dart';
import 'package:siniear_fe/features/meetings/meeting_detail_page.dart';
import 'package:siniear_fe/features/meetings/meeting_data.dart';
import 'package:siniear_fe/features/meetings/meeting_draft.dart';
import 'package:siniear_fe/features/meetings/meeting_repository.dart';
import 'package:siniear_fe/main.dart';

final fixedNow = DateTime(2030, 1, 10, 9);
MeetingDraft validDraft({
  DateTime? start,
  DateTime? end,
  DateTime? deadline,
  String? description,
  int? capacity,
}) => MeetingDraft(
  title: '새로운 동네 산책',
  interest: MeetingInterest.walk,
  startAt: start ?? DateTime(2030, 1, 11, 10),
  endAt: end ?? DateTime(2030, 1, 11, 11),
  deadlineAt: deadline ?? DateTime(2030, 1, 11, 9),
  location: '동네 공원 정문',
  capacity: capacity ?? 6,
  description: description ?? '물 한 병을 챙겨 함께 걸어요.',
);

class ControlledCreateRepository extends InMemoryMeetingRepository {
  ControlledCreateRepository() : super(now: () => fixedNow);
  Completer<MeetingSnapshot> pending = Completer();
  int requests = 0;
  @override
  Future<MeetingSnapshot> create(MeetingDraft draft) {
    requests++;
    return pending.future;
  }

  Future<MeetingSnapshot> accept(MeetingDraft draft) => super.create(draft);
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
    Size size = const Size(400, 1256),
    double bottom = 0,
  }) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = FakeViewPadding(top: 32, bottom: bottom);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
  }

  Widget app(Widget child) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: SiniearTheme.light,
    locale: const Locale('ko', 'KR'),
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('ko', 'KR')],
    home: child,
  );
  Finder field(String label) => find.widgetWithText(SiniearTextField, label);
  Future<void> see(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }

  Future<void> chooseTimes(WidgetTester tester) async {
    final singleDate = find.text('날짜').evaluate().isNotEmpty;
    for (final hour in ['10', '11', '9']) {
      if (!singleDate || hour != '11') {
        final dateButton = find.widgetWithText(OutlinedButton, '날짜 선택').first;
        await see(tester, dateButton);
        await tester.tap(dateButton);
        await tester.pumpAndSettle();
        expect(find.byType(DatePickerDialog), findsOneWidget);
        await tester.tap(find.text('선택'));
        await tester.pumpAndSettle();
      }
      final timeButton = find.widgetWithText(OutlinedButton, '시간 선택').first;
      await see(tester, timeButton);
      await tester.tap(timeButton);
      await tester.pumpAndSettle();
      final inputs = find.descendant(
        of: find.byType(TimePickerDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(inputs.first, hour);
      await tester.enterText(inputs.last, '00');
      await tester.tap(find.text('선택'));
      await tester.pumpAndSettle();
    }
  }

  Future<void> fillForm(WidgetTester tester) async {
    await see(tester, field('모임 이름'));
    await tester.enterText(field('모임 이름'), '새로운 동네 산책');
    await tester.tap(find.widgetWithText(OutlinedButton, '산책 · 취미 · 운동 중 선택'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, '산책'));
    await tester.pumpAndSettle();
    await chooseTimes(tester);
    await see(tester, field('모임 장소'));
    await tester.enterText(field('모임 장소'), '동네 공원 정문');
    await see(tester, find.widgetWithText(OutlinedButton, '참가할 인원을 선택하세요'));
    await tester.tap(find.widgetWithText(OutlinedButton, '참가할 인원을 선택하세요'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('6명'),
      100,
      scrollable: find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('6명'));
    await tester.pumpAndSettle();
    await see(tester, field('모임 소개'));
    await tester.enterText(field('모임 소개'), '물 한 병을 챙겨 함께 걸어요.');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
  }

  testWidgets('Screen 06 renders Figma field heights, counter and footer', (
    tester,
  ) async {
    screen(tester);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: app(MeetingCreatePage(now: () => fixedNow)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('번개모임 만들기'), findsOneWidget);
    expect(find.text('날짜'), findsOneWidget);
    expect(find.text('시작 날짜'), findsNothing);
    expect(find.text('종료 날짜'), findsNothing);
    expect(
      tester.getSize(find.widgetWithText(OutlinedButton, '날짜 선택').first).width,
      352,
    );
    final timeFields = find.widgetWithText(OutlinedButton, '시간 선택');
    expect(
      tester.getTopLeft(timeFields.at(0)).dy,
      tester.getTopLeft(timeFields.at(1)).dy,
    );
    expect(tester.getSize(timeFields.at(0)).width, 168);
    expect(find.text('0 / 5,000'), findsOneWidget);
    final fields = tester
        .widgetList<TextFormField>(find.byType(TextFormField))
        .toList();
    expect(fields, hasLength(3));
    expect(tester.getSize(find.byWidget(fields.first)).height, 56);
    expect(tester.getSize(find.byWidget(fields.last)).height, 120);
    expect(
      tester.getTopLeft(find.widgetWithText(FilledButton, '번개모임 게시하기')).dy,
      1184,
    );
    expect(tester.takeException(), isNull);
    if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
      await tester.runAsync(() async {
        final image =
            await (key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory('build').create(recursive: true);
        await File(
          'build/meeting_create_preview.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });

  testWidgets('Required field validation prevents publishing an empty draft', (
    tester,
  ) async {
    screen(tester);
    final repo = InMemoryMeetingRepository(now: () => fixedNow);
    await tester.pumpWidget(
      app(MeetingCreatePage(repository: repo, now: () => fixedNow)),
    );
    await tester.tap(find.text('번개모임 게시하기'));
    await tester.pumpAndSettle();
    expect(find.text('모임 이름을 입력해 주세요.'), findsOneWidget);
    expect(find.text('관심사를 선택해 주세요.'), findsOneWidget);
    expect(find.text('모임 날짜를 선택해 주세요.'), findsOneWidget);
    expect(find.text('종료 시간을 선택해 주세요.'), findsOneWidget);
    expect(find.text('신청 마감 날짜와 시간을 선택해 주세요.'), findsOneWidget);
    expect(repo.createdMeetings, isEmpty);
    expect(find.byType(MeetingCreatePage), findsOneWidget);
  });

  testWidgets(
    'Real pickers and posting open created detail and update the shared Explore list',
    (tester) async {
      screen(tester, size: const Size(400, 1040));
      final repo = InMemoryMeetingRepository();
      await tester.pumpWidget(SiniearApp(meetingRepository: repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('모임 찾기'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('＋ 번개모임 만들기'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('＋ 번개모임 만들기'));
      await tester.pumpAndSettle();
      await fillForm(tester);
      await tester.tap(find.text('번개모임 게시하기'));
      await tester.pumpAndSettle();
      expect(find.byType(MeetingDetailPage), findsOneWidget);
      expect(find.byType(MeetingCreatePage), findsNothing);
      expect(find.text('새로운 동네 산책'), findsOneWidget);
      expect(find.text('물 한 병을 챙겨 함께 걸어요.'), findsOneWidget);
      expect(repo.createdMeetings, hasLength(1));
      expect(
        repo.createdMeetings.single.meeting.endAt!.isAfter(
          repo.createdMeetings.single.meeting.startAt!,
        ),
        isTrue,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ExplorePage), findsOneWidget);
      expect(find.text('가까운 모임 13개'), findsOneWidget);
      expect(find.text('새로운 동네 산책'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '새로운 동네');
      await tester.pumpAndSettle();
      expect(find.byType(SiniearMeetingCard), findsOneWidget);
      await tester.tap(find.text('새로운 동네 산책'));
      await tester.pumpAndSettle();
      expect(find.text('물 한 병을 챙겨 함께 걸어요.'), findsOneWidget);
      expect(repo.createdMeetings, hasLength(1));
    },
  );

  testWidgets(
    'Publishing waits for success, blocks duplicate requests and preserves input after failure',
    (tester) async {
      screen(tester);
      final repo = ControlledCreateRepository();
      final draft = validDraft();
      await tester.pumpWidget(
        app(
          MeetingCreatePage(
            repository: repo,
            initialDraft: draft,
            now: () => fixedNow,
          ),
        ),
      );
      await tester.tap(find.text('번개모임 게시하기'));
      await tester.pump();
      expect(find.text('게시 중…'), findsOneWidget);
      expect(find.byType(MeetingDetailPage), findsNothing);
      await tester.tap(find.text('게시 중…'));
      expect(repo.requests, 1);
      repo.pending.completeError(
        const MeetingRequestException('게시 요청에 실패했어요. 다시 시도해 주세요.'),
      );
      await tester.pumpAndSettle();
      expect(find.text('게시 요청에 실패했어요. 다시 시도해 주세요.'), findsOneWidget);
      expect(find.text('새로운 동네 산책'), findsOneWidget);
      expect(repo.createdMeetings, isEmpty);
      repo.pending = Completer();
      await tester.tap(find.text('번개모임 게시하기'));
      await tester.pump();
      repo.pending.complete(await repo.accept(draft));
      await tester.pumpAndSettle();
      expect(repo.requests, 2);
      expect(repo.createdMeetings, hasLength(1));
      expect(find.byType(MeetingDetailPage), findsOneWidget);
    },
  );

  testWidgets(
    'Dirty drafts ask before leaving and keep values when continuing',
    (tester) async {
      screen(tester);
      final repo = InMemoryMeetingRepository(now: () => fixedNow);
      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) => Scaffold(
              body: FilledButton(
                onPressed: () => Navigator.of(context).push<MeetingDetail>(
                  MaterialPageRoute(
                    builder: (_) => MeetingCreatePage(
                      repository: repo,
                      now: () => fixedNow,
                    ),
                  ),
                ),
                child: const Text('작성 열기'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('작성 열기'));
      await tester.pumpAndSettle();
      await tester.enterText(field('모임 이름'), '작성 중인 모임');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.tap(find.text('번개모임 탐색으로 돌아가기'));
      await tester.pumpAndSettle();
      expect(find.text('작성을 그만둘까요?'), findsOneWidget);
      await tester.tap(find.text('계속 작성'));
      await tester.pumpAndSettle();
      expect(find.text('작성 중인 모임'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('작성 취소'));
      await tester.pumpAndSettle();
      expect(find.byType(MeetingCreatePage), findsNothing);
      expect(repo.createdMeetings, isEmpty);
    },
  );

  testWidgets('Description counts graphemes and enforces 5000 characters', (
    tester,
  ) async {
    screen(tester);
    await tester.pumpWidget(app(MeetingCreatePage(now: () => fixedNow)));
    await see(tester, field('모임 소개'));
    await tester.enterText(field('모임 소개'), '가나다🙂');
    await tester.pumpAndSettle();
    expect(find.text('4 / 5,000'), findsOneWidget);
    await tester.enterText(field('모임 소개'), '가' * 5001);
    await tester.pumpAndSettle();
    expect(find.text('5000 / 5,000'), findsOneWidget);
  });

  testWidgets(
    'Small screen, enlarged text and keyboard retain a usable form and submit action',
    (tester) async {
      screen(tester, size: const Size(320, 800), bottom: 24);
      await tester.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2),
              viewInsets: const EdgeInsets.only(bottom: 200),
            ),
            child: child!,
          ),
          home: MeetingCreatePage(now: () => fixedNow),
        ),
      );
      await tester.pumpAndSettle();
      await see(tester, field('모임 소개'));
      await tester.enterText(field('모임 소개'), '모임 소개');
      await tester.pumpAndSettle();
      expect(
        tester
            .getBottomRight(find.widgetWithText(FilledButton, '번개모임 게시하기'))
            .dy,
        lessThanOrEqualTo(600),
      );
      await tester.tap(find.text('번개모임 게시하기'));
      await tester.pumpAndSettle();
      expect(find.text('모임 이름을 입력해 주세요.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'Draft enforces future dates, end order, deadline order, positive capacity and character limit',
    () {
      expect(validDraft().validate(fixedNow), isEmpty);
      expect(validDraft(start: fixedNow).validate(fixedNow), contains('start'));
      expect(
        validDraft(end: DateTime(2030, 1, 11, 10)).validate(fixedNow),
        contains('end'),
      );
      expect(
        validDraft(deadline: DateTime(2030, 1, 11, 10)).validate(fixedNow),
        isEmpty,
      );
      expect(
        validDraft(deadline: DateTime(2030, 1, 11, 10, 1)).validate(fixedNow),
        contains('deadline'),
      );
      expect(
        validDraft(deadline: fixedNow).validate(fixedNow),
        contains('deadline'),
      );
      expect(validDraft(capacity: 0).validate(fixedNow), contains('capacity'));
      expect(
        validDraft(description: '가' * 5001).validate(fixedNow),
        contains('description'),
      );
      expect(
        validDraft(description: '👨‍👩‍👧‍👦' * 5000).validate(fixedNow),
        isEmpty,
      );
    },
  );

  test(
    'Repository saves complete creation data and rejects invalid drafts and expired registrations',
    () async {
      var now = fixedNow;
      final repo = InMemoryMeetingRepository(now: () => now);
      await expectLater(
        repo.create(const MeetingDraft()),
        throwsA(isA<MeetingRequestException>()),
      );
      expect(repo.createdMeetings, isEmpty);
      final result = await repo.create(validDraft());
      expect(result.meeting.endAt, DateTime(2030, 1, 11, 11));
      expect(result.meeting.deadlineAt, DateTime(2030, 1, 11, 9));
      expect(result.meeting.description, '물 한 병을 챙겨 함께 걸어요.');
      expect(result.participants, 0);
      expect(repo.read(result.meeting), same(result));
      now = DateTime(2030, 1, 11, 9);
      await expectLater(
        repo.register(result.meeting),
        throwsA(isA<MeetingRequestException>()),
      );
      expect(repo.read(result.meeting).participants, 0);
    },
  );

  for (final (label, size) in [
    ('portrait', const Size(320, 800)),
    ('landscape', const Size(900, 600)),
  ]) {
    testWidgets('Selected Korean date keeps 29일 on one line in $label', (
      tester,
    ) async {
      screen(tester, size: size);
      await tester.pumpWidget(
        app(
          MeetingCreatePage(
            initialDraft: validDraft(start: DateTime(2026, 11, 29, 10)),
            now: () => DateTime(2026, 11, 18, 9),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final dateField = find.widgetWithText(OutlinedButton, '2026.11.29').first;
      await see(tester, dateField);
      await tester.tap(dateField);
      await tester.pumpAndSettle();
      final title = find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.textContaining('29일'),
      );
      expect(title, findsOneWidget);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: title, matching: find.byType(RichText)),
      );
      final text = paragraph.text.toPlainText();
      final start = text.indexOf('29일');
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: start + 3),
      );
      expect(
        boxes,
        hasLength(1),
        reason: 'The day number and Korean suffix must stay together.',
      );
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    '16 to 17 posting returns to the selected club without leaking into lightning',
    (tester) async {
      screen(tester, size: const Size(400, 1040));
      final repo = InMemoryMeetingRepository(
        memberships: () => ClubMeetingsData.leaderSample.memberships,
      );
      await tester.pumpWidget(
        SiniearApp(
          clubData: ClubMeetingsData.leaderSample,
          meetingRepository: repo,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('모임 찾기'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '동호회'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('＋ 동호회 모임 만들기'));
      await tester.pumpAndSettle();
      expect(find.text('운영 모임 선택'), findsOneWidget);
      await tester.tap(find.text('선택한 동호회로 계속'));
      await tester.pumpAndSettle();
      expect(find.text('동호회 모임 만들기'), findsOneWidget);
      await fillForm(tester);
      await tester.tap(find.text('동호회에 모임 게시하기'));
      await tester.pumpAndSettle();
      expect(find.byType(ExplorePage), findsOneWidget);
      expect(find.text('새로운 동네 산책'), findsOneWidget);
      expect(find.text('함께 그리는 수채화'), findsNothing);
      expect(repo.createdMeetings.single.meeting.clubId, 'walking');
      await tester.tap(find.widgetWithText(OutlinedButton, '번개모임'));
      await tester.pumpAndSettle();
      expect(find.text('새로운 동네 산책'), findsNothing);
      expect(find.text('가까운 모임 12개'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, '동호회'));
      await tester.pumpAndSettle();
      expect(find.text('새로운 동네 산책'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Changing the lightning date moves start and end onto the selected day',
    (tester) async {
      screen(tester);
      final repo = InMemoryMeetingRepository(now: () => fixedNow);
      await tester.pumpWidget(
        app(
          MeetingCreatePage(
            repository: repo,
            initialDraft: validDraft(),
            now: () => fixedNow,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '2030.01.11').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('12'));
      await tester.tap(find.text('선택'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('번개모임 게시하기'));
      await tester.pumpAndSettle();
      expect(
        repo.createdMeetings.single.meeting.startAt,
        DateTime(2030, 1, 12, 10),
      );
      expect(
        repo.createdMeetings.single.meeting.endAt,
        DateTime(2030, 1, 12, 11),
      );
    },
  );
  for (final endHour in [1, 23]) {
    testWidgets(
      'Lightning end hour $endHour cannot imply an unselected next day',
      (tester) async {
        screen(tester);
        final repo = InMemoryMeetingRepository(now: () => fixedNow);
        await tester.pumpWidget(
          app(
            MeetingCreatePage(
              repository: repo,
              initialDraft: validDraft(
                start: DateTime(2030, 1, 11, 23),
                end: DateTime(2030, 1, 12, endHour),
              ),
              now: () => fixedNow,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('번개모임 게시하기'));
        await tester.pumpAndSettle();
        expect(find.text('종료는 시작 이후로 설정해 주세요.'), findsOneWidget);
        expect(repo.createdMeetings, isEmpty);
      },
    );
  }
}
