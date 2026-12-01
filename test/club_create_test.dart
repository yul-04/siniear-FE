import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/explore/club_account_scope.dart';
import 'package:siniear_fe/features/explore/club_meetings_data.dart';
import 'package:siniear_fe/features/explore/club_selection_page.dart';
import 'package:siniear_fe/features/explore/explore_data.dart';
import 'package:siniear_fe/features/meetings/meeting_create_page.dart';
import 'package:siniear_fe/features/meetings/meeting_draft.dart';
import 'package:siniear_fe/features/meetings/meeting_repository.dart';

final now = DateTime(2030, 1, 10, 9);
MeetingDraft draft(String clubId) => MeetingDraft(
  clubId: clubId,
  title: '회원 산책',
  interest: MeetingInterest.walk,
  startAt: DateTime(2030, 1, 11, 10),
  endAt: DateTime(2030, 1, 11, 11),
  deadlineAt: DateTime(2030, 1, 11, 9),
  location: '보라매공원',
  capacity: 6,
  description: '함께 걸어요.',
);

void main() {
  setUpAll(() async {
    final fonts = FontLoader('Noto Sans KR');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/NotoSansKR-$weight.otf'));
    }
    await fonts.load();
    final icons = FontLoader('MaterialIcons');
    icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  void screen(WidgetTester tester, [Size size = const Size(400, 1040)]) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = const FakeViewPadding(top: 32);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
  }

  Widget app(Widget child) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: SiniearTheme.light,
    home: child,
  );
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

  testWidgets('16 selection renders Figma card and fixed footer', (
    tester,
  ) async {
    screen(tester);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: app(
          const ClubSelectionPage(data: ClubMeetingsData.leaderSample),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('동호회 선택')).dy, 80);
    expect(tester.getTopLeft(find.text('가입한 동호회 2개')).dy, 224);
    expect(tester.getTopLeft(find.text('산책 · 서울 동작구').first).dy, 289);
    expect(
      tester.getTopLeft(find.widgetWithText(FilledButton, '선택한 동호회로 계속')).dy,
      968,
    );
    expect(find.text('모임장 · 선택됨'), findsOneWidget);
    await capture(tester, key, 'club_selection_preview');
    expect(tester.takeException(), isNull);
  });
  testWidgets('16-1 empty state offers lightning creation', (tester) async {
    screen(tester);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: app(
          const ClubSelectionPage(
            data: ClubMeetingsData(memberships: [], meetings: []),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('가입한 동호회가 없어요'), findsOneWidget);
    expect(find.text('선택한 동호회로 계속'), findsNothing);
    await capture(tester, key, 'club_selection_empty_preview');
    await tester.tap(find.text('번개모임 만들기'));
    await tester.pumpAndSettle();
    expect(find.byType(MeetingCreatePage), findsOneWidget);
    expect(find.text('번개모임 게시하기'), findsOneWidget);
  });
  testWidgets('17 reuses 06 form with club notice and shorter description', (
    tester,
  ) async {
    screen(tester, const Size(400, 1328));
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: app(
          const MeetingCreatePage(
            clubId: 'walking',
            clubData: ClubMeetingsData.leaderSample,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('동호회 모임 만들기'), findsOneWidget);
    expect(find.text('이 동호회 회원만 참여할 수 있어요.'), findsOneWidget);
    final fields = tester
        .widgetList<TextFormField>(find.byType(TextFormField))
        .toList();
    expect(tester.getSize(find.byWidget(fields.last)).height, 88);
    expect(
      InputDecorator.containerOf(
        tester.element(find.byType(EditableText).last),
      )!.size.height,
      88,
    );
    expect(
      tester
          .widget<TextField>(find.byType(TextField).first)
          .decoration!
          .hintStyle!
          .color,
      SiniearColors.navInactive,
    );
    expect(
      tester.getTopLeft(find.widgetWithText(FilledButton, '동호회에 모임 게시하기')).dy,
      1256,
    );
    await capture(tester, key, 'club_create_preview');
    await tester.tap(find.text('동호회에 모임 게시하기'));
    await tester.pumpAndSettle();
    expect(find.text('모임 이름을 입력해 주세요.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test(
    'Repository allows approved members and rejects pending and foreign memberships',
    () async {
      var account = ClubMeetingsData.leaderSample;
      final repo = InMemoryMeetingRepository(
        now: () => now,
        memberships: () => account.memberships,
      );
      final result = await repo.create(draft('walking'));
      expect(result.meeting.clubId, 'walking');
      expect(result.meeting.clubName, '동작구 걷기 동호회');
      expect((await repo.create(draft('painting'))).meeting.clubId, 'painting');
      await expectLater(
        repo.create(draft('foreign')),
        throwsA(isA<MeetingRequestException>()),
      );
      account = const ClubMeetingsData(
        memberships: [
          ClubMembership(
            id: 'walking',
            name: '대기',
            filterLabel: '대기',
            role: ClubRole.leader,
            status: ClubMembershipStatus.pending,
          ),
        ],
        meetings: [],
      );
      await expectLater(
        repo.create(draft('walking')),
        throwsA(isA<MeetingRequestException>()),
      );
      await expectLater(
        repo.register(result.meeting),
        throwsA(isA<MeetingRequestException>()),
      );
      account = ClubMeetingsData.sample;
      expect((await repo.create(draft('walking'))).meeting.clubId, 'walking');
      expect((await repo.register(result.meeting)).participants, 1);
      expect(repo.createdMeetings, hasLength(3));
    },
  );
  testWidgets(
    '17 direct entry and changed account cannot publish using route data',
    (tester) async {
      screen(tester);
      Widget scoped(ClubMeetingsData account) => app(
        ClubAccountScope(
          data: account,
          child: MeetingCreatePage(
            clubId: 'walking',
            clubData: ClubMeetingsData.leaderSample,
            initialDraft: draft('walking'),
            now: () => now,
          ),
        ),
      );
      await tester.pumpWidget(scoped(ClubMeetingsData.leaderSample));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, '동호회에 모임 게시하기'),
            )
            .onPressed,
        isNotNull,
      );
      await tester.pumpWidget(
        scoped(const ClubMeetingsData(memberships: [], meetings: [])),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, '동호회에 모임 게시하기'),
            )
            .onPressed,
        isNull,
      );
      expect(find.text('가입 승인이 필요한 동호회예요.'), findsOneWidget);
      expect(
        tester.widget<TextFormField>(find.byType(TextFormField).first).enabled,
        isFalse,
      );
    },
  );
  testWidgets('17 fits small screens with large type and keyboard', (
    tester,
  ) async {
    screen(tester, const Size(320, 800));
    await tester.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(2),
            viewInsets: const EdgeInsets.only(bottom: 240),
          ),
          child: child!,
        ),
        home: const MeetingCreatePage(
          clubId: 'walking',
          clubData: ClubMeetingsData.leaderSample,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('모임 소개'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('동호회에 모임 게시하기'), findsOneWidget);
  });
}
