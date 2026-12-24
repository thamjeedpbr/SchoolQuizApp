import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:hywill/widgets/quiz/quiz_play_header.dart';
import 'package:hywill/widgets/quiz_pick/choice_tile.dart';

/// The layout pieces shared by more than one screen.
void main() {
  Future<void> pump(WidgetTester tester, Widget child, {double scale = 1}) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: const Size(360, 780), textScaler: TextScaler.linear(scale)),
        child: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)),
      ),
    ));
  }

  testWidgets('a picked choice carries a tick, and only that one', (tester) async {
    var picked = 0;
    await pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => Row(
          children: [
            for (var i = 0; i < 2; i++)
              Expanded(
                child: ChoiceTile(
                  selected: picked == i,
                  label: 'Choice $i',
                  leading: const SizedBox(width: 40, height: 40),
                  onTap: () => setState(() => picked = i),
                ),
              ),
          ],
        ),
      ),
    );
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    await tester.tap(find.text('Choice 1'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    final tick = tester.getCenter(find.byIcon(Icons.check_rounded));
    expect(tick.dx, greaterThan(180), reason: 'the tick moved to the second tile');
  });

  for (final scale in [1.0, 1.25]) {
    testWidgets('the start bar keeps a short button under a long choice, text x$scale', (tester) async {
      var started = false;
      await pump(
        tester,
        StartBar(
          summary: 'Environmental Science · Match the pairs · 5 in a minute',
          label: 'Start',
          onPressed: () => started = true,
        ),
        scale: scale,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Start'), findsOneWidget);

      await tester.tap(find.text('Start'));
      expect(started, isTrue);
    });
  }

  testWidgets('the timed clock is large, on a thick bar', (tester) async {
    await pump(tester, const QuizSetTimer(remaining: 42, fraction: 0.7, urgent: false));

    expect(tester.getSize(find.text('0:42')).height, greaterThanOrEqualTo(24));
    expect(tester.takeException(), isNull);
  });
}
