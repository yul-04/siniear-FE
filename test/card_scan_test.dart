import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/card_book/card_scan_page.dart';
import 'package:siniear_fe/features/card_book/card_qr_page.dart';
import 'package:siniear_fe/features/card_book/card_qr_preview.dart';
import 'package:siniear_fe/main.dart';
import 'card_qr_test.dart' as fixtures;

const id = 'opaque-exchange-token.example-signature';

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized()
        .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });
  setUpAll(() async {
    final fonts = FontLoader('Noto Sans KR');
    for (final style in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/NotoSansKR-$style.otf'));
    }
    await fonts.load();
  });

  test(
    'Opaque exchange tokens are accepted; URLs and structured payloads are rejected',
    () {
      expect(scannedExchangeToken(id), id);
      for (final raw in [
        '',
        'https://example.com/$id',
        '{"id":"$id"}',
        'invalid token with spaces',
        '../cards/$id',
      ]) {
        expect(scannedExchangeToken(raw), isNull);
      }
      expect(
        scanCameraErrorMessage(MobileScannerErrorCode.permissionDenied),
        contains('카메라 사용 권한'),
      );
      expect(
        scanCameraErrorMessage(MobileScannerErrorCode.unsupported),
        contains('카메라가 없어요'),
      );
      expect(
        scanCameraErrorMessage(MobileScannerErrorCode.genericError),
        contains('카메라를 시작하지 못했어요'),
      );
    },
  );

  testWidgets('Q02 matches Figma geometry with the original scan guide', (
    t,
  ) async {
    fixtures.screen(t);
    final key = GlobalKey();
    await t.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: key,
          child: CardScanPage(
            cameraBuilder: (_, _) =>
                const ColoredBox(key: ValueKey('camera'), color: Colors.black),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(
      t.getTopLeft(find.byKey(const ValueKey('camera'))),
      const Offset(24, 216),
    );
    expect(
      t.getSize(find.byKey(const ValueKey('camera'))),
      const Size(352, 352),
    );
    expect(t.getSize(find.byType(SvgPicture)), const Size(288, 288));
    expect(t.getTopLeft(find.byType(SvgPicture)), const Offset(56, 248));
    expect(
      t.getTopLeft(find.text('상대방의 QR을 네모 안에 맞춰주세요')),
      const Offset(24, 584),
    );
    expect(t.takeException(), isNull);
    if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
      await t.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          'build/q02-preview.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });

  testWidgets(
    'Valid scan stops camera, deduplicates callbacks, and resumes after result returns',
    (t) async {
      fixtures.screen(t);
      late ValueChanged<List<String>> detect;
      final result = Completer<void>();
      final received = <String>[];
      await t.pumpWidget(
        MaterialApp(
          home: CardScanPage(
            cameraBuilder: (_, onDetect) {
              detect = onDetect;
              return const SizedBox(key: ValueKey('camera'));
            },
            onScanned: (value) {
              received.add(value);
              return result.future;
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      detect([id]);
      detect([id]);
      await t.pump();
      await t.pump();
      expect(received, [id]);
      expect(find.byKey(const ValueKey('camera')), findsNothing);
      result.complete();
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('camera')), findsOneWidget);
    },
  );

  testWidgets(
    'Invalid and ambiguous QR codes do not proceed; background detection is ignored',
    (t) async {
      fixtures.screen(t);
      late ValueChanged<List<String>> detect;
      var calls = 0;
      await t.pumpWidget(
        MaterialApp(
          home: CardScanPage(
            cameraBuilder: (_, onDetect) {
              detect = onDetect;
              return const SizedBox();
            },
            onScanned: (_) async {
              calls++;
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      detect(['https://example.com']);
      await t.pump();
      expect(find.textContaining('신이어 명함 QR이 아니에요'), findsOneWidget);
      detect([id, 'another-opaque-exchange-token']);
      await t.pump();
      expect(find.text('명함 QR을 하나씩 비춰주세요.'), findsOneWidget);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      detect([id]);
      await t.pump();
      expect(calls, 0);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    },
  );

  testWidgets('Default scan result does not claim to save and can scan again', (
    t,
  ) async {
    fixtures.screen(t);
    late ValueChanged<List<String>> detect;
    await t.pumpWidget(
      MaterialApp(
        home: CardScanPage(
          cameraBuilder: (_, onDetect) {
            detect = onDetect;
            return const SizedBox();
          },
        ),
      ),
    );
    await t.pumpAndSettle();
    detect([id]);
    await t.pumpAndSettle();
    expect(find.text('명함 QR을 읽었어요'), findsOneWidget);
    expect(find.text(id), findsNothing);
    await t.tap(find.text('다시 스캔'));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Result failure allows retry and removal while processing is safe',
    (t) async {
      fixtures.screen(t);
      late ValueChanged<List<String>> detect;
      await t.pumpWidget(
        MaterialApp(
          home: CardScanPage(
            cameraBuilder: (_, onDetect) {
              detect = onDetect;
              return const SizedBox();
            },
            onScanned: (_) async => throw StateError('failed'),
          ),
        ),
      );
      await t.pumpAndSettle();
      detect([id]);
      await t.pumpAndSettle();
      expect(find.textContaining('읽은 명함을 처리하지 못했어요'), findsOneWidget);
      detect([id]);
      await t.pumpWidget(const MaterialApp(home: SizedBox()));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('320px and large text keep scan area and controls usable', (
    t,
  ) async {
    fixtures.screen(t, narrow: true);
    await t.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: CardScanPage(cameraBuilder: (_, _) => const SizedBox()),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('QR 보여주기'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Q01 scan buttons open Q02, returning preserves selected card', (
    t,
  ) async {
    fixtures.screen(t);
    await t.pumpWidget(
      SiniearApp(
        showMemberHome: true,
        cardRepository: await fixtures.personal(),
        groupCardRepository: qrPreviewGroups(),
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.widgetWithText(SiniearButton, '명함 교환'));
    await t.tap(find.widgetWithText(SiniearButton, '명함 교환'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(OutlinedButton, '개인 명함 · 햇살산책'));
    await t.pumpAndSettle();
    await t.tap(find.text('우리동네 공작소'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(SiniearButton, 'QR 스캔하기'));
    await t.pumpAndSettle();
    expect(find.byType(CardScanPage), findsOneWidget);
    await t.tap(find.widgetWithText(SiniearButton, 'QR 보여주기'));
    await t.pumpAndSettle();
    expect(find.byType(CardQrPage), findsOneWidget);
    expect(find.text('모임 명함 · 우리동네 공작소'), findsOneWidget);
  });
}
