import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/calls/call_delete_dialog.dart';
import 'package:siniear_fe/features/calls/call_detail_page.dart';
import 'package:siniear_fe/features/calls/call_schedule_form_page.dart';
import 'package:siniear_fe/features/calls/calls_controller.dart';
import 'package:siniear_fe/features/calls/calls_data.dart';
import 'package:siniear_fe/features/calls/calls_page.dart';
import 'package:siniear_fe/main.dart';

class ControlledCalls extends CallsController {
  Completer<void> pending = Completer();
  int saves = 0;
  @override
  Future<void> save(CallScheduleDraft draft, {String? id}) {
    saves++;
    return pending.future;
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
  void screen(WidgetTester tester, [Size size = const Size(400, 1040)]) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = const FakeViewPadding(top: 32);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
  }

  Widget app(Widget child, {CallsController? controller, bool large = false}) =>
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: SiniearTheme.light,
        locale: const Locale('ko', 'KR'),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('ko', 'KR')],
        builder: (context, child) {
          Widget body = large
              ? MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: const TextScaler.linear(2)),
                  child: child!,
                )
              : child!;
          if (controller != null) {
            body = CallsScope(controller: controller, child: body);
          }
          return body;
        },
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

  Future<void> manage(WidgetTester tester) async {
    await tester.tap(find.text('전화 일정 관리'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    '05-2 existing schedule matches Figma selections, fields and footer',
    (tester) async {
      screen(tester);
      final controller = CallsController();
      addTearDown(controller.dispose);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: app(
            CallScheduleFormPage(
              controller: controller,
              schedule: controller.value.schedules.first,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('전화 일정 설정')).dy, 80);
      expect(tester.getTopLeft(find.text('전화 받을 시간')).dy, 376);
      expect(tester.getTopLeft(find.text('받을 전화번호 · 회원정보의 등록 번호')).dy, 496);
      expect(
        tester.getTopLeft(find.widgetWithText(FilledButton, '일정 저장')).dy,
        968,
      );
      expect(
        tester
            .widget<SiniearChoiceButton>(
              find.widgetWithText(SiniearChoiceButton, '화'),
            )
            .selected,
        isTrue,
      );
      expect(
        tester
            .widget<SiniearChoiceButton>(
              find.widgetWithText(SiniearChoiceButton, '목'),
            )
            .selected,
        isTrue,
      );
      await capture(tester, key, 'call_schedule_form_preview');
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    '05-2 creates with real time picker, explicit consent and updates next call',
    (tester) async {
      screen(tester);
      final controller = CallsController(
        data: const CallsData(schedules: [], records: []),
        now: () => DateTime(2030, 1, 10, 9),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(app(const CallsPage(), controller: controller));
      await tester.pumpAndSettle();
      await tester.tap(find.text('＋ 전화 일정 추가'));
      await tester.pumpAndSettle();
      for (final day in ['화', '목', '월']) {
        await tester.tap(find.widgetWithText(OutlinedButton, day));
      }
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '오후'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '오전'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '2:00'));
      await tester.pumpAndSettle();
      final inputs = find.descendant(
        of: find.byType(TimePickerDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(inputs.first, '9');
      await tester.enterText(inputs.last, '30');
      await tester.tap(find.text('선택'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('일정 저장'));
      await tester.pumpAndSettle();
      expect(find.text('안부전화 수신에 동의해 주세요.'), findsOneWidget);
      expect(controller.value.schedules, isEmpty);
      await tester.tap(find.text('안부전화를 받는 것에 동의합니다.\n일정 등록에 필요한 동의예요.'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('일정 저장'));
      await tester.pumpAndSettle();
      expect(find.byType(CallScheduleFormPage), findsNothing);
      expect(find.text('1월 14일 (월)\n오전 9시 30분'), findsOneWidget);
      expect(controller.value.schedules.single.weekdays, [1]);
      expect(
        controller.value.schedules.single.nextAt,
        DateTime(2030, 1, 14, 9, 30),
      );
    },
  );
  testWidgets('05-2 edits a disabled schedule without duplicating it', (
    tester,
  ) async {
    screen(tester);
    final controller = CallsController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(app(const CallsPage(), controller: controller));
    await tester.pumpAndSettle();
    await manage(tester);
    await tester.tap(find.text('수정').last);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(OutlinedButton, '오전'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '10:00'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '꺼짐'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, '금'));
    await tester.tap(find.text('일정 저장'));
    await tester.pumpAndSettle();
    expect(controller.value.schedules, hasLength(2));
    expect(controller.value.schedules.last.id, 'sat');
    expect(controller.value.schedules.last.weekdays, [5, 6]);
    expect(controller.value.schedules.last.enabled, isFalse);
    expect(find.text('매주 금·토'), findsOneWidget);
  });
  testWidgets('05-4 keeping and deleting affect only the selected schedule', (
    tester,
  ) async {
    screen(tester);
    final controller = CallsController();
    addTearDown(controller.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: app(const CallsPage(), controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    await manage(tester);
    await tester.tap(find.text('삭제').first);
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.widgetWithText(SingleChildScrollView, '일정을 삭제할까요?')),
      const Size(352, 320),
    );
    await capture(tester, key, 'call_delete_confirmation_preview');
    await tester.tap(find.text('유지하기'));
    await tester.pumpAndSettle();
    expect(controller.value.schedules, hasLength(2));
    await tester.tap(find.text('삭제').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('일정 삭제'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(controller.value.schedules.single.id, 'sat');
    expect(controller.value.records, hasLength(2));
    await tester.tap(find.text('안부전화로 돌아가기'));
    await tester.pumpAndSettle();
    expect(find.text('예정된 안부전화가 없어요.'), findsOneWidget);
  });
  testWidgets('05-3 preserves call metadata and displays every summary state', (
    tester,
  ) async {
    screen(tester);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: app(CallDetailPage(record: CallsData.sample.records.first)),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('통화 요약')).dy, 336);
    expect(find.text('통화 시간 · 12분'), findsOneWidget);
    await capture(tester, key, 'call_detail_preview');
    for (final (state, text) in [
      (CallSummaryStatus.processing, '통화 요약을 정리하고 있어요.\n완료되면 이곳에서 확인할 수 있어요.'),
      (CallSummaryStatus.failed, '통화 요약을 만들지 못했어요.\n통화 기록은 그대로 남아 있어요.'),
      (CallSummaryStatus.none, '연결되지 않은 통화에는\n요약이 제공되지 않아요.'),
    ]) {
      await tester.pumpWidget(
        app(
          CallDetailPage(
            record: CallRecord(
              id: state.name,
              date: '11월 10일 (화) 오후 2시',
              status: CallStatus.unanswered,
              summaryStatus: state,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(text), findsOneWidget);
      expect(find.text('미응답'), findsOneWidget);
      expect(find.text('통화 시간 · 연결되지 않음'), findsOneWidget);
    }
  });
  testWidgets(
    'Dirty edits ask before discarding and leave saved schedules unchanged',
    (tester) async {
      screen(tester);
      final controller = CallsController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(app(const CallsPage(), controller: controller));
      await tester.pumpAndSettle();
      await manage(tester);
      await tester.tap(find.text('수정').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '월'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('설정을 그만둘까요?'), findsOneWidget);
      await tester.tap(find.text('계속 설정'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<SiniearChoiceButton>(
              find.widgetWithText(SiniearChoiceButton, '월'),
            )
            .selected,
        isTrue,
      );
      await tester.tap(find.text('반복 일정으로 돌아가기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('변경 취소'));
      await tester.pumpAndSettle();
      expect(find.byType(CallScheduleFormPage), findsNothing);
      expect(controller.value.schedules.first.weekdays, [2, 4]);
    },
  );
  testWidgets(
    'Saving blocks repeated requests and preserves changes after failure',
    (tester) async {
      screen(tester);
      final controller = ControlledCalls();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        app(
          CallScheduleFormPage(
            controller: controller,
            schedule: controller.value.schedules.first,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, '월'));
      await tester.tap(find.text('일정 저장'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.onPressed, isNull);
      expect(controller.saves, 1);
      controller.pending.completeError(StateError('저장 요청에 실패했어요.'));
      await tester.pumpAndSettle();
      expect(find.text('저장 요청에 실패했어요.'), findsOneWidget);
      expect(
        tester
            .widget<SiniearChoiceButton>(
              find.widgetWithText(SiniearChoiceButton, '월'),
            )
            .selected,
        isTrue,
      );
      controller.pending = Completer();
      await tester.tap(find.text('일정 저장'));
      await tester.pump();
      expect(controller.saves, 2);
      controller.pending.completeError(StateError('다시 시도해 주세요.'));
      await tester.pumpAndSettle();
    },
  );
  testWidgets('Delete failure leaves the dialog open and allows retry', (
    tester,
  ) async {
    screen(tester);
    var attempts = 0;
    await tester.pumpWidget(
      app(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => CallDeleteDialog(
                  onDelete: () async {
                    if (++attempts == 1) throw StateError('failed');
                  },
                ),
              ),
              child: const Text('삭제 열기'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('삭제 열기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('일정 삭제'));
    await tester.pumpAndSettle();
    expect(find.text('삭제하지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
    await tester.tap(find.text('일정 삭제'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.byType(Dialog), findsNothing);
  });
  testWidgets('Schedule changes survive leaving and reopening Calls', (
    tester,
  ) async {
    screen(tester);
    await tester.pumpWidget(const SiniearApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('안부전화').first);
    await tester.pumpAndSettle();
    await manage(tester);
    await tester.tap(find.widgetWithText(OutlinedButton, '끄기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('안부전화로 돌아가기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('홈'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('안부전화').first);
    await tester.pumpAndSettle();
    expect(find.text('예정된 안부전화가 없어요.'), findsOneWidget);
  });
  testWidgets(
    'Small screen and large text keep form and delete confirmation usable',
    (tester) async {
      screen(tester, const Size(320, 800));
      final controller = CallsController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        app(
          CallScheduleFormPage(
            controller: controller,
            schedule: controller.value.schedules.first,
          ),
          large: true,
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('이 일정으로 전화 받기'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => CallDeleteDialog(onDelete: () async {}),
                ),
                child: const Text('열기'),
              ),
            ),
          ),
          large: true,
        ),
      );
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('유지하기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('유지하기'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
  test(
    'Schedule validation and next occurrence cover empty days, consent, phone and week rollover',
    () async {
      CallScheduleDraft draft({
        Set<int> days = const {1},
        bool consent = true,
        int hour = 0,
      }) => CallScheduleDraft(
        weekdays: days,
        hour: hour,
        minute: 0,
        consented: consent,
        enabled: true,
      );
      final controller = CallsController();
      addTearDown(controller.dispose);
      await expectLater(controller.save(draft(days: {})), throwsStateError);
      await expectLater(
        controller.save(draft(consent: false)),
        throwsStateError,
      );
      await expectLater(controller.save(draft(hour: 24)), throwsStateError);
      controller.value = const CallsData(
        schedules: [],
        records: [],
        phoneVerified: false,
      );
      await expectLater(controller.save(draft()), throwsStateError);
      expect(draft().nextAt(DateTime(2030, 1, 7)), DateTime(2030, 1, 14));
      expect(
        draft().nextAt(DateTime(2030, 1, 6, 23, 59)),
        DateTime(2030, 1, 7),
      );
      expect(controller.value.schedules, isEmpty);
    },
  );
}
