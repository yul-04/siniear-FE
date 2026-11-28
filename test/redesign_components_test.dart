import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/design_system/redesign/preview_page.dart';

void main() {
  testWidgets(
    'Cards without a user photo use a neutral avatar, while supplied photos and characters take priority',
    (tester) async {
      const photo = AssetImage('assets/cards/card-avatar.png');
      for (final mode in ['default', 'photo', 'character', 'hidden']) {
        final image = mode == 'photo' ? photo : null;
        final character = mode == 'character' ? const Icon(Icons.eco) : null;
        await tester.pumpWidget(
          MaterialApp(
            theme: SiniearTheme.light,
            home: Scaffold(
              body: SizedBox(
                width: 352,
                child: Column(
                  children: [
                    SiniearPersonalCardFront(
                      displayName: '회원',
                      job: '',
                      headline: '',
                      avatarImage: image,
                      avatar: character,
                      showAvatar: mode != 'hidden',
                    ),
                    SiniearGroupCard(
                      group: '동호회',
                      displayName: '회원',
                      membership: '회원',
                      avatarImage: image,
                      avatar: character,
                      showAvatar: mode != 'hidden',
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('card-default-avatar')),
          mode == 'default' ? findsNWidgets(2) : findsNothing,
        );
        expect(
          find.byType(Image),
          mode == 'photo' ? findsNWidgets(2) : findsNothing,
        );
        if (mode == 'photo') {
          expect(
            tester
                .widgetList<Image>(find.byType(Image))
                .every((w) => w.image == photo),
            isTrue,
          );
        }
        expect(
          find.byIcon(Icons.eco),
          mode == 'character' ? findsNWidgets(2) : findsNothing,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );
  setUpAll(() async {
    final fonts = FontLoader('Noto Sans KR');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/NotoSansKR-$weight.otf'));
    }
    await fonts.load();
    for (final (family, files) in [
      (
        'IBM Plex Sans KR',
        ['IBMPlexSansKR-Light.ttf', 'IBMPlexSansKR-Regular.ttf'],
      ),
      ('NanumGothic', ['NanumGothic-Regular.ttf']),
    ]) {
      final loader = FontLoader(family);
      for (final file in files) {
        loader.addFont(rootBundle.load('assets/fonts/$file'));
      }
      await loader.load();
    }
  });

  Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
    if (!const bool.fromEnvironment('CAPTURE_DESIGN_PREVIEW')) return;
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory('build').create(recursive: true);
      await File(
        'build/redesign_$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<void> see(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      300,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 100,
    );
    await tester.pumpAndSettle();
  }

  for (final (size, scale) in [
    (const Size(400, 1040), 1.0),
    (const Size(320, 800), 2.0),
  ]) {
    testWidgets(
      'Catalogue controls remain usable at ${size.width}px and ${scale}x text',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            theme: SiniearTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: const RedesignPreviewPage(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('명함첩'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<SiniearProfileNavigation>(
                find.byType(SiniearProfileNavigation),
              )
              .selected,
          SiniearProfileDestination.cards,
        );
        await see(tester, find.byType(SiniearCardColorSelector));
        final red = find.bySemanticsLabel('빨강');
        await tester.ensureVisible(red);
        await tester.tap(red);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<SiniearCardColorSelector>(
                find.byType(SiniearCardColorSelector),
              )
              .selected,
          SiniearCardColor.red,
        );
        for (final style in SiniearPersonalCardStyle.values) {
          await tester.scrollUntilVisible(
            find.text(style.label),
            -200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(find.text(style.label));
          await tester.tap(find.text(style.label));
          await tester.pumpAndSettle();
          await see(tester, find.byType(SiniearPersonalCardFront).first);
          expect(
            tester
                .widget<SiniearPersonalCardFront>(
                  find.byType(SiniearPersonalCardFront).first,
                )
                .style,
            style,
          );
          await see(tester, find.byType(SiniearPersonalCardBack));
          expect(
            tester
                .widget<SiniearPersonalCardBack>(
                  find.byType(SiniearPersonalCardBack),
                )
                .style,
            style,
          );
        }
        await see(tester, find.byType(SiniearVisibilityToggle));
        await tester.tap(find.text('공개'));
        await tester.pumpAndSettle();
        expect(find.text('비공개'), findsOneWidget);
        await see(tester, find.text('프로참석러'));
        await tester.tap(find.text('프로참석러'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<SiniearActivityTitleSelector>(
                find.byType(SiniearActivityTitleSelector),
              )
              .selected,
          '프로참석러',
        );
        await see(tester, find.byType(SiniearFavoriteButton));
        await tester.tap(find.byType(SiniearFavoriteButton));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<SiniearFavoriteButton>(find.byType(SiniearFavoriteButton))
              .selected,
          isTrue,
        );
        await see(tester, find.byType(SiniearReplyToggle));
        await tester.tap(find.byType(SiniearReplyToggle));
        await tester.pumpAndSettle();
        expect(find.text('알려주셔서 고마워요'), findsOneWidget);
        await see(tester, find.byTooltip('댓글 메뉴'));
        await tester.tap(find.byTooltip('댓글 메뉴'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('수정').last);
        await tester.tap(find.text('수정').last);
        await tester.pumpAndSettle();
        expect(find.text('수정 선택'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Figma component sheets render with exported asset geometry', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 1040);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sheets = <String, List<Widget>>{
      'profile': [
        const SiniearProfileAvatar(),
        const SiniearProfileInfo(label: '나눌 수 있는 것', value: '기계 수리 · 공구 사용'),
        const SiniearProfileField(label: '명함 이름', hintText: '햇살산책'),
        const SiniearProfileField(
          label: '한 줄 소개',
          multiline: true,
          hintText: '고치는 경험을 나누고,\n새로운 것을 함께 배우는 사람',
        ),
        SiniearCardLink(label: '개인 명함', help: '경험과 앞으로 하고 싶은 일', onTap: () {}),
        SiniearAIProfileEntry(onTap: () {}),
        const SiniearProfileChatBubble(message: '어떤 일을 하셨나요'),
        SiniearVisibilityToggle(isPublic: true, onChanged: (_) {}),
        SiniearActivityTitleSelector(
          options: const ['창립 멤버', '프로참석러', '번개모임마스터'],
          selected: '창립 멤버',
          onChanged: (_) {},
        ),
      ],
      'cards': [
        for (final style in SiniearPersonalCardStyle.values)
          SiniearPersonalCardFront(
            displayName: '햇살산책',
            job: '설비 관리',
            ageGroup: '60대',
            headline: '고치는 손길로\n이웃을 잇는 사람',
            style: style,
          ),
        for (final style in SiniearPersonalCardStyle.values)
          SiniearPersonalCardBack(
            job: '설비 관리 30년간의 경험',
            activityGoals: '생활용품 만들기\n이웃과 배움 나누기',
            interests: '목공 · 스마트폰 사진',
            style: style,
          ),
        const SiniearGroupCard(
          group: '우리동네 공작소',
          displayName: '햇살산책',
          ageGroup: '60대',
          membership: '가입 1년차 · 2026.11.01 가입',
        ),
        const SiniearGroupCardBack(
          role: '도구 사용 도우미',
          introduction: '만들고 고치는 경험을\n이웃과 나누고 싶어요',
        ),
        SiniearPersonalCardFront(
          displayName: '햇살산책',
          job: '설비 관리',
          headline: '고치는 손길로\n이웃을 잇는 사람',
          onFavoriteChanged: (_) {},
        ),
      ],
      'community': [
        const SiniearNextMeetingCard(
          category: '참가 확정 · 다음 일정',
          title: '아침 공원 산책',
          when: '11월 12일 (목) 오전 10시',
          location: '보라매공원 정문 앞 · 6명 참여',
        ),
        SiniearCommentEntry(initial: '햇', onTap: () {}),
        SiniearCommentMenu(onEdit: () {}, onDelete: () {}, onClose: () {}),
        SiniearCommentItem(
          initial: '산',
          author: '동네산책 · 작성자',
          content: '편한 신발로 오세요!\n물 한 병도 챙겨오시면 좋아요',
          time: '1시간 전',
          onReply: () {},
          replyCount: 1,
          onToggleReplies: () {},
        ),
        SiniearProfileNavigation(
          selected: SiniearProfileDestination.profile,
          onSelected: (_) {},
        ),
        for (final icon in SiniearRedesignIcon.values)
          Center(child: SiniearRedesignSvg(icon)),
      ],
    };
    for (final entry in sheets.entries) {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: RepaintBoundary(
                  key: key,
                  child: ColoredBox(
                    color: Colors.white,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final component in entry.value) ...[
                          component,
                          const SizedBox(height: 16),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final element in find.byType(SiniearRedesignSvg).evaluate()) {
        final svg = element.widget as SiniearRedesignSvg;
        expect(
          tester.getSize(
            find.byElementPredicate(
              (candidate) => identical(candidate, element),
            ),
          ),
          Size(svg.icon.width, svg.icon.height),
        );
      }
      for (final element in find.byType(SvgPicture).evaluate()) {
        final svg = element.widget as SvgPicture;
        expect(svg.bytesLoader, isA<SvgAssetLoader>());
      }
      await capture(tester, key, entry.key);
      expect(tester.takeException(), isNull);
    }
  });
}
