import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/design_system/design_system.dart';
import 'package:siniear_fe/design_system/redesign/redesign.dart';
import 'package:siniear_fe/features/card_book/card_book_repository.dart';
import 'package:siniear_fe/features/card_book/received_card_view.dart';
import 'package:siniear_fe/features/profile/personal_card_page.dart';
import 'package:siniear_fe/features/profile/personal_card_repository.dart';
import 'package:siniear_fe/features/profile/profile_repository.dart';

void main() {
  for (final style in SiniearPersonalCardStyle.values) {
    testWidgets(
      '$style packs nonempty rows from the bottom using actual line heights',
      (t) async {
        for (final (job, goals, interests) in [
          ('설비 관리', '', '목공'),
          ('설비 관리\n수리 봉사', '', '목공'),
          ('설비 관리', '경험 나누기', '목공'),
          ('설비 관리\n수리 봉사', '경험 나누기\n함께 배우기', '목공'),
          ('설비 관리', '', ''),
          ('', '경험 나누기', '목공'),
        ]) {
          await t.pumpWidget(
            MaterialApp(
              theme: SiniearTheme.light,
              home: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: 352,
                    child: SiniearPersonalCardBack(
                      style: style,
                      job: job,
                      activityGoals: goals,
                      interests: interests,
                    ),
                  ),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          final card = t.getRect(find.byType(SiniearPersonalCardBack));
          final values = [
            job,
            goals,
            interests,
          ].where((value) => value.isNotEmpty).toList();
          final rects = values
              .map((value) => t.getRect(find.text(value)))
              .toList();
          expect(rects.last.bottom, closeTo(card.bottom - 16, .01));
          for (var i = 1; i < rects.length; i++) {
            expect(rects[i].top - rects[i - 1].bottom, closeTo(8, .01));
          }
          if (job.isNotEmpty) {
            final rect = t.getRect(find.text(job));
            expect(rect.height, closeTo(job.contains('\n') ? 40 : 20, .01));
            expect(
              t.getRect(find.text('직무')).bottom,
              closeTo(rect.bottom, .01),
            );
          } else {
            expect(find.text('직무'), findsNothing);
          }
          if (goals.isEmpty) expect(find.text('앞으로의 활동'), findsNothing);
          if (interests.isEmpty) expect(find.text('관심사'), findsNothing);
          expect(t.takeException(), isNull);
        }
      },
    );
    testWidgets(
      '$style fits experience and other back fields without overlap',
      (t) async {
        await t.pumpWidget(
          MaterialApp(
            theme: SiniearTheme.light,
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 288,
                  child: SiniearPersonalCardBack(
                    style: style,
                    job: '30년간 설비 관리',
                    activityGoals: '함께 만들기\n경험 나누기',
                    interests: '목공 · 산책',
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('직무'), findsOneWidget);
        expect(find.text('기존 약력'), findsNothing);
        final card = t.getRect(find.byType(SiniearPersonalCardBack));
        final experience = t.getRect(find.text('30년간 설비 관리'));
        final goals = t.getRect(find.text('함께 만들기\n경험 나누기'));
        final interests = t.getRect(find.text('목공 · 산책'));
        expect(experience.bottom, lessThan(goals.top));
        expect(goals.bottom, lessThan(interests.top));
        expect(interests.bottom, lessThan(card.bottom));
        expect(t.takeException(), isNull);
      },
    );
  }
  for (final public in [true, false]) {
    testWidgets('Owner card respects experience visibility: $public', (
      t,
    ) async {
      final profiles = LocalProfileRepository(
        initial: ProfileData({
          ...ProfileData.sample.values,
          'experience': '설비 관리 30년',
          'job_title': '앞면에 표시할 직무',
        }),
      );
      final cards = LocalPersonalCardRepository(profiles);
      await cards.save(
        null,
        PersonalCardSettings(
          visibleFields: ['job_title', if (public) 'experience'],
        ),
      );
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: PersonalCardPage(profiles: profiles, cards: cards),
        ),
      );
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.byType(SiniearPersonalCardBack),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      expect(find.text('설비 관리 30년'), public ? findsOneWidget : findsNothing);
      expect(find.text('기존 약력'), findsNothing);
      expect(
        t
            .widget<SiniearPersonalCardBack>(
              find.byType(SiniearPersonalCardBack),
            )
            .job,
        public ? '설비 관리 30년' : '',
      );
      expect(t.takeException(), isNull);
    });
    testWidgets('Received card uses only public experience: $public', (
      t,
    ) async {
      final card = ReceivedCard({
        'id': 'peer-card',
        'kind': 'personal',
        'name': '이웃',
        'template_key': 'default',
        'color_code': '#1D961B',
        'fields': {
          'job_title': '앞면에 표시할 직무',
          if (public) 'experience': '공개된 약력',
        },
      });
      await t.pumpWidget(
        MaterialApp(
          theme: SiniearTheme.light,
          home: Scaffold(
            body: ReceivedCardView(
              card: card,
              repository: LocalCardBookRepository(),
              back: true,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('공개된 약력'), public ? findsOneWidget : findsNothing);
      expect(find.text('기존 약력'), findsNothing);
      expect(find.text('앞면에 표시할 직무'), findsNothing);
      expect(
        t
            .widget<SiniearPersonalCardBack>(
              find.byType(SiniearPersonalCardBack),
            )
            .job,
        public ? '공개된 약력' : '',
      );
      expect(t.takeException(), isNull);
    });
  }
}
