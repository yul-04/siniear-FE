import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siniear_fe/design_system/design_system.dart';

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets(
      'Many medium keyword filters stay on one swipeable row at ${scale}x',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 800);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        String? selected;
        await tester.pumpWidget(
          MaterialApp(
            theme: SiniearTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(24),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: SiniearFilterRow(
                    children: [
                      for (var index = 0; index < 10; index++)
                        SiniearChoiceButton(
                          label: '키워드 $index',
                          selected: false,
                          textStyle: SiniearTypography.formMedium,
                          onPressed: () => selected = '키워드 $index',
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final scrollable = tester.state<ScrollableState>(
          find.byType(Scrollable),
        );
        expect(scrollable.position.maxScrollExtent, greaterThan(0));
        expect(
          tester.getTopLeft(find.text('키워드 0')).dy,
          tester.getTopLeft(find.text('키워드 9')).dy,
        );
        await tester.drag(find.byType(SiniearFilterRow), const Offset(-220, 0));
        await tester.pumpAndSettle();
        expect(scrollable.position.pixels, greaterThan(0));
        await tester.ensureVisible(find.text('키워드 9'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('키워드 9'));
        expect(selected, '키워드 9');
        expect(tester.takeException(), isNull);
      },
    );
  }
}
