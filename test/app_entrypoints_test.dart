import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/app.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/dev/preview_app.dart';
import 'package:siniear_fe/features/home/member_home_page.dart';
import 'package:siniear_fe/features/settings/settings_page.dart';
import 'package:siniear_fe/features/profile/personal_card_page.dart';
import 'package:siniear_fe/features/card_book/card_exchange_page.dart';
import 'package:siniear_fe/features/meetings/meeting_redesign_preview.dart';

void main() {
  test(
    'Production entry has no dependency on review screens or development entry points',
    () {
      final root = Directory.current.uri;
      final pending = <Uri>[root.resolve('lib/main.dart')], visited = <Uri>{};
      final imports = RegExp(r'''(?:import|export)\s+['"]([^'"]+)['"]''');
      while (pending.isNotEmpty) {
        final uri = pending.removeLast();
        if (!visited.add(uri)) continue;
        final source = File.fromUri(uri).readAsStringSync();
        for (final match in imports.allMatches(source)) {
          final path = match[1]!;
          if (path.startsWith('package:siniear_fe/')) {
            pending.add(
              root.resolve(
                'lib/${path.substring('package:siniear_fe/'.length)}',
              ),
            );
          } else if (!path.contains(':')) {
            pending.add(uri.resolve(path));
          }
        }
      }
      expect(
        visited.where(
          (uri) =>
              uri.path.contains('/dev/') ||
              uri.path.endsWith('_preview.dart') ||
              uri.path.endsWith('/preview_page.dart'),
        ),
        isEmpty,
      );
      for (final file in ['lib/main.dart', 'lib/app.dart']) {
        expect(File(file).readAsStringSync(), isNot(contains('PREVIEW')));
      }
    },
  );
  void screen(WidgetTester t) {
    t.view.physicalSize = const Size(400, 1040);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
  }

  testWidgets(
    'Default app opens current home and only current navigation/settings',
    (t) async {
      screen(t);
      await t.pumpWidget(const SiniearApp());
      await t.pumpAndSettle();
      expect(find.byType(MemberHomePage), findsOneWidget);
      expect(find.text('나의 두 번째 명함'), findsOneWidget);
      final nav = t.widget<SiniearProfileNavigation>(
        find.byType(SiniearProfileNavigation),
      );
      expect(nav.selected, SiniearProfileDestination.home);
      final routes = t.widget<MaterialApp>(find.byType(MaterialApp)).routes!;
      expect(
        routes.keys.where(
          (r) => r.contains('preview') || r.contains('design-system'),
        ),
        isEmpty,
      );
      await t.tap(find.byTooltip('설정'));
      await t.pumpAndSettle();
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(find.text('로그아웃'), findsOneWidget);
      await t.tap(find.text('‹  이전 화면으로'));
      await t.pumpAndSettle();
      expect(find.byType(MemberHomePage), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Development entry preserves explicit card and meeting previews without API login',
    (t) async {
      screen(t);
      await t.pumpWidget(await buildPreviewApp(profileScreen: 'N03-B'));
      await t.pumpAndSettle();
      expect(
        t.widget<PersonalCardPage>(find.byType(PersonalCardPage)).initialStyle,
        SiniearPersonalCardStyle.pattern,
      );
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
      await t.pumpWidget(await buildPreviewApp(profileScreen: 'Q04'));
      await t.pumpAndSettle();
      expect(find.byType(CardExchangePage), findsOneWidget);
      expect(find.text('명함을 저장했어요'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
      await t.pumpWidget(await buildPreviewApp(meetings: true));
      await t.pumpAndSettle();
      expect(find.byType(MeetingRedesignPreviewPage), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
