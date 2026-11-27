import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/features/card_book/card_book_repository.dart';
import 'package:siniear_fe/features/card_book/card_exchange_repository.dart';
import 'package:siniear_fe/features/card_book/card_qr_page.dart';
import 'package:siniear_fe/features/card_book/card_qr_preview.dart';
import 'package:siniear_fe/features/card_book/share_card_selection_page.dart';
import 'package:siniear_fe/features/profile/group_card_repository.dart';
import 'package:siniear_fe/features/profile/personal_card_repository.dart';
import 'package:siniear_fe/features/profile/profile_repository.dart';
import 'card_qr_test.dart' as fixtures;

class Offers extends LocalCardExchangeRepository {
  Offers() : super(book: LocalCardBookRepository(), cards: []);
  final ids = <String>[];
  @override
  Future<CardExchangeOffer> offer(String cardId) {
    ids.add(cardId);
    return super.offer(cardId);
  }
}

class Groups extends LocalGroupCardRepository {
  bool fail = true;
  final pending = Completer<List<GroupCardData>>();
  bool wait = false;
  @override
  Future<List<GroupCardData>> load() async {
    if (wait) return pending.future;
    if (fail) throw const ApiException('명함 목록 오류');
    return qrPreviewGroups().load();
  }
}

void main() {
  setUpAll(() async {
    final fonts = FontLoader('Noto Sans KR');
    for (final style in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/NotoSansKR-$style.otf'));
    }
    await fonts.load();
  });
  testWidgets(
    'Q05 matches Figma row positions, typography and original arrow slots',
    (t) async {
      fixtures.screen(t);
      final boundaryKey = GlobalKey();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          debugShowCheckedModeBanner: false,
          home: RepaintBoundary(
            key: boundaryKey,
            child: ShareCardSelectionPage(
              personalCards: await fixtures.personal(),
              groupCards: qrPreviewGroups(),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final links = find.byType(SiniearCardLink);
      expect(links, findsNWidgets(3));
      for (var i = 0; i < 3; i++) {
        expect(t.getTopLeft(links.at(i)), Offset(24, 208 + 104.0 * i));
        expect(t.getSize(links.at(i)), const Size(352, 88));
      }
      expect(find.text('햇살산책 · 나의 두 번째 명함'), findsOneWidget);
      expect(find.text('모임 명함 · 회원 · 가입 1년차'), findsNWidgets(2));
      expect(
        t.getSize(find.byType(SiniearRedesignSvg).first),
        const Size(24, 24),
      );
      expect(
        t.getTopLeft(find.widgetWithText(SiniearButton, '선택 취소')),
        const Offset(24, 968),
      );
      expect(t.takeException(), isNull);
      if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
        await t.runAsync(() async {
          final image =
              await (boundaryKey.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'build/q05-preview.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    },
  );

  testWidgets(
    'Cancel and same choice preserve token; a new card issues exactly one offer',
    (t) async {
      fixtures.screen(t);
      final offers = Offers();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: CardQrPage(
            personalCards: await fixtures.personal(),
            groupCards: qrPreviewGroups(),
            exchanges: offers,
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> open() async {
        await t.tap(find.widgetWithText(OutlinedButton, '개인 명함 · 햇살산책'));
        await t.pumpAndSettle();
        expect(find.byType(ShareCardSelectionPage), findsOneWidget);
      }

      await open();
      await t.tap(find.text('선택 취소'));
      await t.pumpAndSettle();
      expect(offers.ids, ['local-personal-card']);
      await open();
      await t.tap(find.text('개인 명함'));
      await t.pumpAndSettle();
      expect(offers.ids.length, 1);
      await open();
      await t.tap(find.text('우리동네 공작소'));
      await t.pumpAndSettle();
      expect(offers.ids, ['local-personal-card', 'card-workshop']);
      expect(
        find.widgetWithText(OutlinedButton, '모임 명함 · 우리동네 공작소'),
        findsOneWidget,
      );
      expect(find.byType(QrImageView), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Load errors are retryable and no private or synthetic card fills the empty list',
    (t) async {
      fixtures.screen(t);
      final groups = Groups();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ShareCardSelectionPage(
            personalCards: await fixtures.personal(),
            groupCards: groups,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('명함 목록 오류'), findsOneWidget);
      expect(find.byType(SiniearCardLink), findsNothing);
      groups.fail = false;
      await t.tap(find.text('다시 불러오기'));
      await t.pumpAndSettle();
      expect(find.byType(SiniearCardLink), findsNWidgets(3));
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: ShareCardSelectionPage(
            personalCards: LocalPersonalCardRepository(
              LocalProfileRepository(),
            ),
            groupCards: LocalGroupCardRepository(),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.textContaining('공유할 명함이 아직 없어요'), findsOneWidget);
      expect(find.byType(SiniearCardLink), findsNothing);
    },
  );

  testWidgets('Late response after account change is not shown', (t) async {
    fixtures.screen(t);
    var account = 'first';
    final groups = Groups()..wait = true;
    await t.pumpWidget(
      MaterialApp(
        home: ShareCardSelectionPage(
          personalCards: await fixtures.personal(),
          groupCards: groups,
          account: () => account,
        ),
      ),
    );
    await t.pump();
    account = 'second';
    groups.pending.complete(await qrPreviewGroups().load());
    await t.pumpAndSettle();
    expect(find.byType(SiniearCardLink), findsNothing);
    expect(find.textContaining('계정이 변경됐어요'), findsOneWidget);
  });

  testWidgets('320px and 2x text supports a long scrollable membership list', (
    t,
  ) async {
    fixtures.screen(t, narrow: true);
    final originals = await qrPreviewGroups().load();
    final groups = LocalGroupCardRepository(
      cards: [
        for (var i = 0; i < 12; i++)
          GroupCardData({
            ...originals.first.values,
            'id': 'card-$i',
            'group': {
              ...originals.first.group,
              'id': 'group-$i',
              'name': '이웃과 함께하는 공작소 $i',
            },
          }),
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
        home: ShareCardSelectionPage(
          personalCards: await fixtures.personal(),
          groupCards: groups,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('이웃과 함께하는 공작소 11'), 300);
    expect(find.text('이웃과 함께하는 공작소 11'), findsOneWidget);
    expect(find.text('선택 취소'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
