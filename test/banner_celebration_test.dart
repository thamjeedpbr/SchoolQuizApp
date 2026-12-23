import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Banner;
import 'package:hywill/models/models.dart';
import 'package:hywill/widgets/dashboard/banner_celebration.dart';
import 'package:hywill/widgets/dashboard/banners.dart';

Widget _app(Banner banner, {bool still = false}) => MaterialApp(
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: Scaffold(body: DashboardBannerCard(banner: banner)),
        ),
      ),
    );

Banner _banner(String? animation) =>
    Banner.fromJson({'id': 1, 'title': 'Republic Day', 'tap_animation': animation});

void main() {
  testWidgets('a tap plays the Republic Day animation, which then clears away', (tester) async {
    await tester.pumpWidget(_app(_banner('republic_day')));
    await tester.tap(find.text('Republic Day'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Happy Republic Day!'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.byType(RepublicDayCelebration), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an unknown animation, none, or animations turned off play nothing', (tester) async {
    for (final (name, still) in [('diwali', false), (null, false), ('republic_day', true)]) {
      await tester.pumpWidget(_app(_banner(name), still: still));
      await tester.tap(find.text('Republic Day'), warnIfMissed: false);
      await tester.pump();
      expect(find.byType(RepublicDayCelebration), findsNothing);
    }
  });
}
