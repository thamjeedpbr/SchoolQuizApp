import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hywill/models/models.dart';
import 'package:hywill/widgets/journey/journey_node.dart';
import 'package:material_ui/material_ui.dart';

/// Pictures inside the "Level N" line of the name tag: the stars, nothing else.
Future<int> _stars(WidgetTester tester, String state, {int number = 128, bool still = false}) async {
  await tester.pumpWidget(MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: still),
      child: Center(
        child: JourneyNode(
          level: JourneyLevel.fromJson({'number': number, 'title': 'Explorer', 'xp_required': 10, 'state': state}),
          tagOnLeft: false,
          time: ValueNotifier<double>(0),
          onOpen: () {},
        ),
      ),
    ),
  ));
  if (!still) await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  final line = find.ancestor(of: find.text('Level $number'), matching: find.byType(Row)).first;
  return find.descendant(of: line, matching: find.byType(SvgPicture)).evaluate().length;
}

void main() {
  testWidgets('only a cleared level wears three gold stars', (tester) async {
    expect(await _stars(tester, 'done'), 3);
    expect(await _stars(tester, 'current'), 0);
    expect(await _stars(tester, 'locked'), 0);
  });

  testWidgets('with reduced motion the stars are there at once', (tester) async {
    expect(await _stars(tester, 'done', still: true), 3);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
