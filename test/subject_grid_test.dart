import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hywill/models/models.dart';
import 'package:hywill/services/features.dart';
import 'package:hywill/state/auth_store.dart';
import 'package:hywill/widgets/dashboard/subject_row.dart';
import 'package:hywill/widgets/shared.dart';

/// Subjects are a grid, three to a line on a phone: pushed sideways, a child
/// never learned there were more than three.
void main() {
  const names = [
    'Maths',
    'English',
    'Environmental Science',
    'പരിസരപഠനം',
    'General Knowledge',
    'സാമൂഹ്യശാസ്ത്രം',
    'Hindi',
  ];

  Future<void> pump(WidgetTester tester, {required double width}) async {
    tester.view.physicalSize = Size(width, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final features = Features(AuthStore(await SharedPreferences.getInstance()));

    await tester.pumpWidget(Provider.value(
      value: features,
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: DashboardSubjectRow(
              subjects: [
                for (var i = 0; i < names.length; i++) Subject(id: i + 1, code: 'S$i', name: names[i]),
              ],
            ),
          ),
        ),
      ),
    ));
  }

  /// How many cards sit on each line, top to bottom, read from their pictures.
  List<int> lines(WidgetTester tester) {
    final perLine = <double, int>{};
    for (final pill in find.byType(SubjectMark).evaluate()) {
      final y = tester.getCenter(find.byElementPredicate((e) => e == pill)).dy;
      perLine[y] = (perLine[y] ?? 0) + 1;
    }
    return perLine.values.toList();
  }

  // 320 is the narrowest phone; an overflow there fails the test by itself.
  for (final width in [320.0, 360.0, 412.0]) {
    testWidgets('three to a line, all on screen, at $width', (tester) async {
      await pump(tester, width: width);

      expect(lines(tester), [3, 3, 1]);
      for (final name in names) {
        final box = tester.getRect(find.text(name));
        expect(box.left, greaterThanOrEqualTo(16));
        expect(box.right, lessThanOrEqualTo(width - 16));
      }
    });
  }

  testWidgets('four to a line on a tablet', (tester) async {
    await pump(tester, width: 800);

    expect(lines(tester), [4, 3]);
  });
}
