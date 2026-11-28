import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/features/card_book/card_book_page.dart';
import 'package:siniear_fe/features/card_book/card_book_repository.dart';
import 'package:siniear_fe/features/card_book/card_exchange_page.dart';
import 'package:siniear_fe/features/card_book/card_exchange_repository.dart';
import 'package:siniear_fe/features/card_book/card_scan_page.dart';
import 'card_qr_test.dart' as fixtures;

class TestExchange extends CardExchangeRepository {
  @override
  String account = 'test';
  Future<ReceivedCard> Function()? read;
  Future<SavedCardExchange> Function()? write;
  int saves = 0;
  @override
  Future<ReceivedCard> preview(String id) =>
      read?.call() ?? Future.value(exchangePreviewCard());
  @override
  Future<SavedCardExchange> save(String id, {String? myCardId}) {
    saves++;
    return write!.call();
  }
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
      final font = FontLoader(family);
      for (final file in files) {
        font.addFont(rootBundle.load('assets/fonts/$file'));
      }
      await font.load();
    }
  });

  for (final saved in [false, true]) {
    testWidgets(
      '${saved ? 'Q04' : 'Q03'} matches Figma card and spacing geometry',
      (t) async {
        fixtures.screen(t);
        final book = LocalCardBookRepository();
        final repo = LocalCardExchangeRepository(
          book: book,
          cards: [exchangePreviewCard()],
        );
        final result = saved ? await repo.save(exchangePreviewToken) : null;
        final key = GlobalKey();
        await t.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: SiniearTheme.light,
            home: RepaintBoundary(
              key: key,
              child: CardExchangePage(
                token: exchangePreviewToken,
                repository: repo,
                book: book,
                initialSaved: result,
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        await t.runAsync(
          () => precacheImage(
            const AssetImage('assets/cards/card-avatar.png'),
            t.element(find.byType(Scaffold)),
          ),
        );
        await t.pumpAndSettle();
        expect(
          t.getSize(find.byType(SiniearPersonalCardFront)),
          const Size(352, 200),
        );
        expect(
          t.getTopLeft(find.byType(SiniearPersonalCardFront)),
          Offset(24, saved ? 320 : 208),
        );
        if (saved) {
          expect(find.text('명함을 저장했어요'), findsOneWidget);
          expect(
            t.getSize(
              find.byWidgetPredicate(
                (w) =>
                    w is SiniearRedesignSvg &&
                    w.icon == SiniearRedesignIcon.savedCheck,
              ),
            ),
            const Size(64, 64),
          );
        } else {
          expect(
            t.getTopLeft(find.byType(SiniearPersonalCardBack)),
            const Offset(24, 424),
          );
          expect(find.text('QR로 받은 개인 명함'), findsOneWidget);
        }
        expect(t.takeException(), isNull);
        if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
          await t.runAsync(() async {
            final image =
                await (key.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary)
                    .toImage();
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            await File(
              'build/${saved ? 'q04' : 'q03'}-preview.png',
            ).writeAsBytes(data!.buffer.asUint8List());
            image.dispose();
          });
        }
      },
    );
  }

  testWidgets(
    'Save updates shared book, duplicate scans preserve favorite and first exchange date',
    (t) async {
      fixtures.screen(t);
      final book = LocalCardBookRepository();
      final repo = LocalCardExchangeRepository(
        book: book,
        cards: [exchangePreviewCard()],
      );
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: CardExchangePage(
            token: exchangePreviewToken,
            repository: repo,
            book: book,
          ),
          routes: {'/card-book': (_) => CardBookPage(repository: book)},
        ),
      );
      await t.pumpAndSettle();
      expect((await book.list()).total, 0);
      await t.tap(find.text('명함첩에 저장'));
      await t.pumpAndSettle();
      expect(find.text('명함을 저장했어요'), findsOneWidget);
      final original = await book.read(exchangePreviewCardId);
      await book.favorite(exchangePreviewCardId, true);
      final repeated = await repo.save(exchangePreviewToken);
      expect(repeated.alreadySaved, isTrue);
      expect(repeated.item.favorite, isTrue);
      expect(repeated.item.exchangedAt, original.exchangedAt);
      expect((await book.list()).total, 1);
      await t.tap(find.text('명함첩으로 이동'));
      await t.pumpAndSettle();
      expect(find.text('받은 명함 1장'), findsOneWidget);
      expect(find.text('책마루'), findsOneWidget);
    },
  );

  testWidgets(
    'Failed save never shows Q04; repeated taps submit once; forbidden clears public preview',
    (t) async {
      fixtures.screen(t);
      final result = Completer<SavedCardExchange>();
      final repo = TestExchange()..write = () => result.future;
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: CardExchangePage(
            token: exchangePreviewToken,
            repository: repo,
            book: LocalCardBookRepository(),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('명함첩에 저장'));
      await t.pump();
      expect(repo.saves, 1);
      result.completeError(const ApiException('저장 권한이 없어요.', status: 403));
      await t.pumpAndSettle();
      expect(find.text('명함을 저장했어요'), findsNothing);
      expect(find.text('저장 권한이 없어요.'), findsOneWidget);
      expect(find.byType(SiniearPersonalCardFront), findsNothing);
      expect(
        t.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
    },
  );

  testWidgets('Another account cannot publish a late scan result', (t) async {
    fixtures.screen(t);
    final delayed = Completer<ReceivedCard>();
    final repo = TestExchange()..read = () => delayed.future;
    await t.pumpWidget(
      MaterialApp(
        home: CardExchangePage(
          token: exchangePreviewToken,
          repository: repo,
          book: LocalCardBookRepository(),
        ),
      ),
    );
    await t.pump();
    repo.account = 'other';
    delayed.complete(exchangePreviewCard());
    await t.pumpAndSettle();
    expect(find.byType(SiniearPersonalCardFront), findsNothing);
  });

  testWidgets(
    'Scan confirmation cancels back to scanner without storing a card',
    (t) async {
      fixtures.screen(t);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      late ValueChanged<List<String>> detect;
      final book = LocalCardBookRepository();
      final repo = LocalCardExchangeRepository(
        book: book,
        cards: [exchangePreviewCard()],
      );
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: Builder(
            builder: (context) => CardScanPage(
              cameraBuilder: (_, callback) {
                detect = callback;
                return const ColoredBox(
                  key: ValueKey('camera'),
                  color: Colors.black,
                );
              },
              onScanned: (id) => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      CardExchangePage(token: id, repository: repo, book: book),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      detect([exchangePreviewToken]);
      await t.pumpAndSettle();
      expect(find.byType(CardExchangePage), findsOneWidget);
      expect(find.byKey(const ValueKey('camera')), findsNothing);
      await t.tap(find.text('‹  다시 스캔하기'));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('camera')), findsOneWidget);
      expect((await book.list()).total, 0);
    },
  );

  testWidgets('Both screens remain usable at 320px and 2x text', (t) async {
    fixtures.screen(t, narrow: true);
    final book = LocalCardBookRepository();
    final repo = LocalCardExchangeRepository(
      book: book,
      cards: [exchangePreviewCard()],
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
        home: CardExchangePage(
          token: exchangePreviewToken,
          repository: repo,
          book: book,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.tap(find.text('명함첩에 저장'));
    await t.pumpAndSettle();
    expect(find.text('명함을 저장했어요'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
