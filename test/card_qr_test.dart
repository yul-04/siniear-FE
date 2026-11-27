import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/features/card_book/card_qr_page.dart';
import 'package:siniear_fe/features/card_book/card_book_repository.dart';
import 'package:siniear_fe/features/card_book/card_exchange_repository.dart';
import 'package:siniear_fe/features/card_book/card_qr_preview.dart';
import 'package:siniear_fe/features/profile/profile_repository.dart';
import 'package:siniear_fe/features/profile/personal_card_repository.dart';
import 'package:siniear_fe/features/profile/group_card_repository.dart';
import 'package:siniear_fe/main.dart';

Future<LocalPersonalCardRepository> personal() async {
  final repo = LocalPersonalCardRepository(
    LocalProfileRepository(
      initial: ProfileData({
        ...ProfileData.sample.values,
        'nickname': '햇살산책',
        'card_name_mode': 'nickname',
        'job_title': '설비 관리',
      }),
    ),
  );
  await repo.save(null, const PersonalCardSettings());
  return repo;
}

void screen(WidgetTester t, {bool narrow = false}) {
  t.view.physicalSize = Size(narrow ? 320 : 400, 1040);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 32);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPadding);
}

class ShortOffers extends LocalCardExchangeRepository {
  ShortOffers() : super(book: LocalCardBookRepository(), cards: []);
  bool fail = false;
  @override
  Future<CardExchangeOffer> offer(String cardId) async {
    if (fail) throw const ApiException('QR 발급 실패');
    return CardExchangeOffer(
      token: 'short-lived-exchange-token',
      id: 'offer',
      expiresAt: DateTime.now().toUtc().add(const Duration(seconds: 2)),
    );
  }
}

class ChangingGroups extends LocalGroupCardRepository {
  bool fail = false;
  @override
  Future<List<GroupCardData>> load() async {
    if (fail) throw const ApiException('명함을 불러올 권한이 없어요.', status: 403);
    return LocalGroupCardRepository.preview().load();
  }
}

void main() {
  testWidgets(
    'Expired QR disappears and failed renewal never restores the old token',
    (t) async {
      screen(t);
      final offers = ShortOffers();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: CardQrPage(
            personalCards: await personal(),
            groupCards: LocalGroupCardRepository(),
            exchanges: offers,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(QrImageView), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      expect(find.byType(QrImageView), findsNothing);
      offers.fail = true;
      await t.tap(find.text('QR 새로 만들기'));
      await t.pumpAndSettle();
      expect(find.text('QR 발급 실패'), findsOneWidget);
      expect(find.byType(QrImageView), findsNothing);
      offers.fail = false;
      await t.tap(find.text('QR 새로 만들기'));
      await t.pumpAndSettle();
      expect(find.byType(QrImageView), findsOneWidget);
    },
  );
  setUpAll(() async {
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    final fonts = FontLoader('Noto Sans KR');
    for (final style in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/NotoSansKR-$style.otf'));
    }
    await fonts.load();
  });

  test('QR payload contains exactly the exchange token', () {
    const id = 'opaque-exchange-token.example-signature';
    expect(cardQrData(id), id);
    expect(
      QrValidator.validate(
        data: cardQrData(id),
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.L,
      ).status,
      QrValidationStatus.valid,
    );
    expect(() => cardQrData('  '), throwsA(isA<ApiException>()));
  });

  for (final id in [null, 'card-workshop', 'card-walking']) {
    testWidgets('Q01 geometry and selected card $id', (t) async {
      screen(t);
      final key = GlobalKey();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          debugShowCheckedModeBanner: false,
          home: RepaintBoundary(
            key: key,
            child: CardQrPage(
              personalCards: await personal(),
              groupCards: qrPreviewGroups(),
              initialCardId: id,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(
        t.widget<QrImageView>(find.byType(QrImageView)).key,
        ValueKey(id ?? 'local-personal-card'),
      );
      expect(t.getTopLeft(find.byType(QrImageView)), const Offset(72, 416));
      expect(t.getSize(find.byType(QrImageView)), const Size(256, 256));
      expect(
        t.getTopLeft(find.widgetWithText(SiniearButton, 'QR 스캔하기')),
        const Offset(24, 968),
      );
      expect(t.takeException(), isNull);
      if (const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) {
        await t.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'build/q01-${id ?? 'personal'}.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    });
  }

  testWidgets(
    'Switch cards updates ID and details without saving or creating a card',
    (t) async {
      screen(t);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: CardQrPage(
            personalCards: await personal(),
            groupCards: LocalGroupCardRepository.preview(),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(OutlinedButton, '개인 명함 · 햇살산책'));
      await t.pumpAndSettle();
      await t.tap(find.text('동작구 걷기 동호회'));
      await t.pumpAndSettle();
      expect(
        t.widget<QrImageView>(find.byType(QrImageView)).key,
        const ValueKey('card-walking'),
      );
      expect(find.text('동작구 걷기 동호회'), findsOneWidget);
      expect(find.text('회원 · 가입 1년차'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Refresh failure clears old QR; missing selected card never shares another card',
    (t) async {
      screen(t);
      final groups = ChangingGroups();
      final cards = await personal();
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: CardQrPage(personalCards: cards, groupCards: groups),
        ),
      );
      await t.pumpAndSettle();
      groups.fail = true;
      final refresh = t
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await t.pumpAndSettle();
      await refresh;
      expect(find.byType(QrImageView), findsNothing);
      expect(find.text('명함을 불러올 권한이 없어요.'), findsOneWidget);
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: CardQrPage(
            personalCards: cards,
            groupCards: LocalGroupCardRepository(),
            initialCardId: 'revoked',
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(QrImageView), findsNothing);
      expect(find.textContaining('선택한 명함을 공유할 수 없어요'), findsOneWidget);
    },
  );

  testWidgets('No saved cards is empty and narrow large text remains usable', (
    t,
  ) async {
    screen(t, narrow: true);
    final cards = LocalPersonalCardRepository(LocalProfileRepository());
    await t.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(
            c,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: CardQrPage(
          personalCards: cards,
          groupCards: LocalGroupCardRepository(),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(QrImageView), findsNothing);
    expect(find.text('내 명함 만들기'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(
      MaterialApp(
        theme: SiniearTheme.light,
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(
            c,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: CardQrPage(
          personalCards: await personal(),
          groupCards: LocalGroupCardRepository.preview(),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(QrImageView), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Home exchange opens Q01 and back goes to card book', (t) async {
    screen(t);
    await t.pumpWidget(
      SiniearApp(
        showMemberHome: true,
        cardRepository: await personal(),
        groupCardRepository: LocalGroupCardRepository.preview(),
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.widgetWithText(SiniearButton, '명함 교환'));
    await t.tap(find.widgetWithText(SiniearButton, '명함 교환'));
    await t.pumpAndSettle();
    expect(find.byType(CardQrPage), findsOneWidget);
    await t.tap(find.text('‹  명함첩으로 돌아가기'));
    await t.pumpAndSettle();
    expect(find.byType(CardQrPage), findsNothing);
    expect(find.text('받은 명함 0장'), findsOneWidget);
  });
}
