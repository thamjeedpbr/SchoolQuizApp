import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:hywill/models/topper.dart';
import 'package:hywill/widgets/app_header/app_header.dart';
import 'package:hywill/widgets/dashboard/topper_certificate.dart';

const _schoolDaily = TopperTitle(
  scope: 'school',
  place: 'GUPS Kottooli',
  period: 'daily',
  rank: 1,
  points: 1320,
  outOf: 48,
);
const _districtWeekly = TopperTitle(
  scope: 'district',
  place: 'Kozhikode',
  period: 'weekly',
  rank: 4,
  points: 210,
  outOf: 300,
);

void main() {
  group('the words for a title match the web', () {
    test('first place is the topper', () {
      expect(_schoolDaily.text, "Today's topper at GUPS Kottooli");
      expect(_schoolDaily.inSentence, "today's topper at GUPS Kottooli");
      expect(_schoolDaily.standing, 'First of 48 children, with 1,320 points');
    });

    test('second place down names the place and the period', () {
      expect(_districtWeekly.text, '4th in Kozhikode district this week');
      expect(_districtWeekly.standing, '4th of 300 children, with 210 points');
    });

    test('the overall board, and a board with no place name', () {
      const overall = TopperTitle(scope: 'overall', period: 'all_time', rank: 1, points: 9, outOf: 2);
      const sub = TopperTitle(scope: 'sub_district', period: 'monthly', rank: 2, points: 9, outOf: 2);
      expect(overall.text, 'The all-time topper on Hywill');
      expect(sub.text, '2nd in your sub-district this month');
    });

    test('ordinals', () {
      expect([1, 2, 3, 4, 10, 11, 12, 13, 21, 22, 23, 111].map(ordinal).toList(), [
        '1st',
        '2nd',
        '3rd',
        '4th',
        '10th',
        '11th',
        '12th',
        '13th',
        '21st',
        '22nd',
        '23rd',
        '111th', //
      ]);
    });

    test('the date is India time', () {
      // 20:00 UTC on 20 December is already 21 December in Kerala.
      expect(topperDate(DateTime.utc(2026, 12, 20, 20)), '21 December 2026');
    });

    test('reads the API shape', () {
      final t = TopperTitle.fromJson({
        'scope': 'grade',
        'scope_id': 4,
        'place': 'Class 4',
        'period': 'yearly',
        'period_key': '2026',
        'rank': 3,
        'points': 50,
        'out_of': 12,
        'as_of': null,
      });
      expect(t.text, '3rd in Class 4 this year');
    });
  });

  testWidgets('a topper is congratulated in the greeting, with one button to that certificate', (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppGreeting(name: 'Anu', subtitle: 'Keep learning', title: _schoolDaily, onCertificate: () => opened++),
        ),
      ),
    );

    expect(find.text('Congratulations,'), findsOneWidget);
    expect(find.text('Anu!'), findsOneWidget);
    expect(find.text("You're today's topper at GUPS Kottooli."), findsOneWidget);
    expect(find.textContaining('Keep learning'), findsNothing);

    await tester.tap(find.textContaining('Get your certificate'));
    expect(opened, 1);
  });

  testWidgets('a child with no title gets the usual greeting', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: AppGreeting(name: 'Anu', subtitle: 'Keep learning'))),
    );

    expect(find.textContaining('Good '), findsOneWidget);
    expect(find.textContaining('Keep learning'), findsOneWidget);
    expect(find.textContaining('certificate'), findsNothing);
  });

  testWidgets('the certificate can be downloaded as a PNG or a PDF, like the web', (tester) async {
    final saved = <(Uint8List, String, String)>[];
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final images = (await tester.runAsync(() => CertificateImages.load('female')))!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TopperCertificateSheet(
              name: 'Anu',
              titles: const [_schoolDaily],
              images: images,
              save: (bytes, name, mime) async => saved.add((bytes, name, mime)),
            ),
          ),
        ),
      ),
    );

    for (final label in ['Download PNG', 'Download PDF']) {
      await tester.tap(find.text(label));
      final want = saved.length + 1;
      for (var i = 0; i < 50 && saved.length < want; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
      }
    }

    expect(saved[0].$2, 'hywill-certificate-anu.png');
    expect(saved[0].$3, 'image/png');
    expect(saved[1].$2, 'hywill-certificate-anu.pdf');
    expect(saved[1].$3, 'application/pdf');
    expect(String.fromCharCodes(saved[1].$1.sublist(0, 4)), '%PDF');
  });

  testWidgets('the certificate shares a 1080x1350 PNG of the title picked, with the caption', (tester) async {
    final shared = <(Uint8List, CertificateData)>[];
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final images = (await tester.runAsync(() => CertificateImages.load('female')))!;
    expect(images.logo, isNotNull);
    expect(images.mascot, isNotNull);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TopperCertificateSheet(
              name: 'Anu',
              titles: const [_schoolDaily, _districtWeekly],
              school: 'GUPS Kottooli',
              exam: 'LSS',
              images: images,
              share: (png, data) async => shared.add((png, data)),
            ),
          ),
        ),
      ),
    );

    expect(find.text('You have 2 certificates'), findsOneWidget);
    await tester.tap(find.text('4th in Kozhikode district this week'));
    await tester.pump();

    await tester.tap(find.text('Share on WhatsApp'));
    // Drawing the picture happens on the engine, in real time.
    for (var i = 0; i < 50 && shared.isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }

    final (png, data) = shared.single;
    // PNG signature, then the IHDR width and height.
    expect(png.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    final header = ByteData.sublistView(png, 16, 24);
    expect([header.getUint32(0), header.getUint32(4)], [1080, 1350]);

    expect(data.title, _districtWeekly);
    expect(data.fileName, 'hywill-certificate-anu.png');
    expect(
      data.caption,
      "I'm 4th in Kozhikode district this week on Hywill! 🏆 Practise for the LSS exam with me: https://hywill.in",
    );
  });
}
