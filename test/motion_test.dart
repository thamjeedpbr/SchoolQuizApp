import 'package:flutter_test/flutter_test.dart';
import 'package:hywill/models/models.dart';
import 'package:hywill/services/sound.dart';
import 'package:hywill/widgets/journey/journey_map.dart';
import 'package:hywill/widgets/journey/journey_node.dart';
import 'package:hywill/widgets/quiz/quiz_option_button.dart';
import 'package:hywill/widgets/ui/ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _SilentSound extends Fake with ChangeNotifier implements Sound {
  @override
  Future<void> levelUp() async {}
}

Widget _app(Widget child, {bool still = false}) => ChangeNotifierProvider<Sound>(
      create: (_) => _SilentSound(),
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: const Size(400, 800), disableAnimations: still),
          child: Scaffold(body: child),
        ),
      ),
    );

List<JourneyLevel> _levels(int current, {int count = 6}) => [
      for (var n = 1; n <= count; n++)
        JourneyLevel.fromJson({
          'number': n,
          'xp_required': n * 100,
          'state': n < current ? 'done' : (n == current ? 'current' : 'locked'),
        }),
    ];

double _opacityOf(WidgetTester tester, Finder child) =>
    tester.widget<Opacity>(find.ancestor(of: child, matching: find.byType(Opacity)).first).opacity;

void main() {
  group('timeline helpers', () {
    test('segment is 0 before its window, 1 after, eased inside', () {
      expect(segment(0.1, 0.2, 0.6), 0);
      expect(segment(0.9, 0.2, 0.6), 1);
      expect(segment(0.4, 0.2, 0.6), closeTo(0.5, 1e-9));
      expect(segment(0.4, 0.2, 0.6, Curves.easeOut), greaterThan(0.5));
    });

    test('keyframes holds the ends and blends between stops', () {
      const stops = [0.0, 0.5, 1.0];
      const values = [0.0, 10.0, 4.0];
      expect(keyframes(-1, stops, values), 0);
      expect(keyframes(0.25, stops, values), closeTo(5, 1e-9));
      expect(keyframes(0.75, stops, values), closeTo(7, 1e-9));
      expect(keyframes(2, stops, values), 4);
    });

    test('loopAt wraps, and a negative delay starts part-way through', () {
      expect(loopAt(5, 4), closeTo(0.25, 1e-9));
      expect(loopAt(0, 4, -1), closeTo(0.25, 1e-9));
      expect(pingPong(0), 0);
      expect(pingPong(0.5), 1);
      expect(pingPong(1), 0);
    });
  });

  group('Entrance', () {
    testWidgets('waits out its delay, then arrives, leaving no timer behind', (tester) async {
      await tester.pumpWidget(_app(const Entrance(
        delay: Duration(milliseconds: 100),
        duration: Duration(milliseconds: 200),
        child: Text('hello'),
      )));
      expect(_opacityOf(tester, find.text('hello')), 0);

      await tester.pump(const Duration(milliseconds: 90));
      expect(_opacityOf(tester, find.text('hello')), 0);

      await tester.pump(const Duration(milliseconds: 110));
      expect(_opacityOf(tester, find.text('hello')), greaterThan(0));

      await tester.pumpAndSettle();
      expect(_opacityOf(tester, find.text('hello')), 1);
    });

    testWidgets('with reduced motion it is simply there', (tester) async {
      for (final style in EntranceStyle.values) {
        await tester.pumpWidget(_app(
          Entrance(key: ValueKey(style), style: style, delay: const Duration(seconds: 1), child: const Text('hello')),
          still: true,
        ));
        expect(_opacityOf(tester, find.text('hello')), 1);
        expect(tester.hasRunningAnimations, isFalse);
      }
    });
  });

  group('Pulse', () {
    Widget pulse(int trigger, {bool still = false}) => _app(
          Pulse(trigger: trigger, when: (v) => v != 2, child: const Text('x')),
          still: still,
        );

    testWidgets('bumps on a change it accepts - never on mount', (tester) async {
      await tester.pumpWidget(pulse(0));
      expect(tester.hasRunningAnimations, isFalse);

      await tester.pumpWidget(pulse(1));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();

      await tester.pumpWidget(pulse(2));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('with reduced motion it never moves', (tester) async {
      await tester.pumpWidget(pulse(0, still: true));
      await tester.pumpWidget(pulse(1, still: true));
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  testWidgets('a pressed button does not animate under reduced motion', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_app(Center(child: UiButton(label: 'Go', onPressed: () => taps++)), still: true));
    final press = await tester.startGesture(tester.getCenter(find.text('Go')));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    await press.up();
    await tester.pump();
    expect(taps, 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a progress bar that grows in ends at its value, and starts there under reduced motion', (tester) async {
    double fill() => tester.widget<FractionallySizedBox>(find.byType(FractionallySizedBox)).widthFactor!;

    await tester.pumpWidget(_app(const UiProgressBar(value: 40, growIn: true)));
    expect(fill(), 0);
    await tester.pumpAndSettle();
    expect(fill(), closeTo(0.4, 1e-9));

    await tester.pumpWidget(_app(const UiProgressBar(key: ValueKey('still'), value: 40, growIn: true), still: true));
    expect(fill(), closeTo(0.4, 1e-9));
    expect(tester.hasRunningAnimations, isFalse);
  });

  group('sheets', () {
    Future<void> open(WidgetTester tester, {required bool still}) async {
      await tester.pumpWidget(_app(
        Builder(
          // A bare detector: a Material button's ripple is an animation too.
          builder: (context) => GestureDetector(
            onTap: () => showUiSheet<void>(context, title: 'Level 3', builder: (_) => const Text('inside')),
            child: const Text('open'),
          ),
        ),
        still: still,
      ));
      await tester.tap(find.text('open'));
      await tester.pump();
    }

    testWidgets('slide up from below and settle on the bottom edge', (tester) async {
      await open(tester, still: false);
      await tester.pump(const Duration(milliseconds: 16));
      final early = tester.getTopLeft(find.text('inside')).dy;
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('inside')).dy, lessThan(early));
    });

    testWidgets('are in place at once under reduced motion', (tester) async {
      await open(tester, still: true);
      await tester.pump();
      expect(find.text('inside'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('answers', () {
    QuizOptionList list(ValueChanged<int> onChanged, {int? value, List<int>? correct}) => QuizOptionList(
          options: [
            for (var i = 1; i <= 4; i++) QuestionOption.fromJson({'id': i, 'body': 'Option $i'}),
          ],
          value: value,
          correctIds: correct,
          onChanged: onChanged,
        );

    testWidgets('can be tapped on the very first frame, while still arriving', (tester) async {
      int? picked;
      await tester.pumpWidget(_app(list((id) => picked = id)));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.tap(find.text('Option 4'), warnIfMissed: false);
      expect(picked, 4);
      await tester.pumpAndSettle();
    });

    testWidgets('show the marked state at once under reduced motion', (tester) async {
      await tester.pumpWidget(_app(list((_) {}), still: true));
      expect(tester.hasRunningAnimations, isFalse);

      await tester.pumpWidget(_app(list((_) {}, value: 2, correct: const [3]), still: true));
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.bySemanticsLabel('Option 3. Correct answer'), findsOneWidget);
      expect(find.bySemanticsLabel('Option 2. Your answer, incorrect'), findsOneWidget);
    });
  });

  group('journey', () {
    Widget node(String state, {bool still = false, double time = 0}) => _app(
          Center(
            child: JourneyNode(
              level: JourneyLevel.fromJson({'number': 4, 'xp_required': 10, 'state': state}),
              tagOnLeft: false,
              time: ValueNotifier<double>(time),
              onOpen: () {},
            ),
          ),
          still: still,
        );

    testWidgets('the current level ripples on a running clock, and not at all under reduced motion', (tester) async {
      final paints_ = find.descendant(of: find.byType(JourneyNode), matching: find.byType(CustomPaint));

      // Moving: the ripple layer draws its discs; the dashed ring draws arcs.
      await tester.pumpWidget(node('current', time: 1));
      expect(paints_, findsNWidgets(2));
      expect(tester.renderObject(paints_.first), paints..circle()..circle());

      // Frozen clock: the ring is still there, and no ripple is drawn.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(node('current', still: true));
      expect(tester.hasRunningAnimations, isFalse);
      expect(paints_, findsNWidgets(2));
      expect(tester.renderObject(paints_.first), isNot(paints..circle()));
      expect(tester.renderObject(paints_.last), paints..arc());
    });

    testWidgets('the tick pops in when a level is cleared, and is simply there under reduced motion', (tester) async {
      await tester.pumpWidget(node('current', time: 1));
      await tester.pumpWidget(node('done', time: 1));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();

      // A fresh map, as the phone's setting does not change mid-walk.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(node('current', still: true));
      await tester.pumpWidget(node('done', still: true));
      expect(tester.hasRunningAnimations, isFalse);
    });

    Future<List<int>> walk(WidgetTester tester, {required bool still}) async {
      final arrived = <int>[];
      final steps = <double>[];
      await tester.pumpWidget(_app(
        SingleChildScrollView(
          child: JourneyMap(
            levels: _levels(4),
            walkFrom: 2,
            student: Student.fromJson({'id': 1, 'name': 'Anu'}),
            onSelect: (_) {},
            onStep: steps.add,
            onArrived: arrived.add,
          ),
        ),
        still: still,
      ));
      await tester.pump();
      if (still) {
        expect(steps, isEmpty, reason: 'no walk to follow');
        return arrived;
      }
      expect(arrived, isEmpty, reason: 'still on the way');
      // The road draws, then two stages are walked. The map's clock never
      // stops, so time is stepped rather than settled.
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(steps, [JourneyMap.yOf(2), JourneyMap.yOf(3)]);
      return arrived;
    }

    testWidgets('the pin walks every stage in turn and arrives once', (tester) async {
      expect(await walk(tester, still: false), [4]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('under reduced motion the pin is already there and nothing runs', (tester) async {
      expect(await walk(tester, still: true), [4]);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}
