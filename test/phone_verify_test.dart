import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:hywill/api/api_client.dart';
import 'package:hywill/services/phone_verification.dart';
import 'package:hywill/services/whatsapp_apps.dart';
import 'package:hywill/widgets/auth/phone_verify.dart';

/// Stands in for the Android channel: which apps "are installed", and what was opened.
class _FakeApps extends WhatsAppApps {
  _FakeApps(this.apps);

  final List<WhatsAppApp> apps;
  final opened = <(WhatsAppApp, String?, String)>[];

  @override
  Future<List<WhatsAppApp>> installed() async => apps;

  @override
  Future<bool> open(WhatsAppApp app, {required String? number, required String text}) async {
    opened.add((app, number, text));
    return true;
  }
}

class _QuietApi extends ApiClient {
  _QuietApi() : super(tokenProvider: () => null);

  @override
  Future<dynamic> get(String path, {Query? query, bool anonymous = false}) async => {'status': 'pending'};
}

final _started = PhoneVerificationStart(
  reference: 'ref-1',
  method: 'whatsapp',
  waNumber: '919000000000',
  waText: 'VERIFY ABCDE12345',
  waUrl: 'https://wa.me/919000000000?text=VERIFY%20ABCDE12345',
);

void main() {
  Future<void> open(WidgetTester tester, _FakeApps apps) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PhoneVerifyStep(
              phone: '9847012345',
              service: PhoneVerification(_QuietApi()),
              begin: () async => _started,
              onVerified: (_) {},
              onBack: () {},
              initial: _started,
              launchNow: true,
              apps: apps,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('with both apps installed, nothing opens until the child chooses', (tester) async {
    final apps = _FakeApps([WhatsAppApp.whatsapp, WhatsAppApp.business]);
    await open(tester, apps);

    expect(apps.opened, isEmpty);
    expect(find.text('Open WhatsApp'), findsOneWidget);
    expect(find.text('Open WhatsApp Business'), findsOneWidget);
    expect(find.textContaining('Choose the WhatsApp that uses 98••••••45'), findsOneWidget);

    await tester.tap(find.text('Open WhatsApp Business'));
    await tester.pump();

    expect(apps.opened, [(WhatsAppApp.business, '919000000000', 'VERIFY ABCDE12345')]);
    expect(find.text('Waiting for your message…'), findsOneWidget);
  });

  testWidgets('with one installed, it opens straight away and there is one button', (tester) async {
    final apps = _FakeApps([WhatsAppApp.business]);
    await open(tester, apps);

    expect(apps.opened.single.$1, WhatsAppApp.business);
    expect(find.text('Open WhatsApp'), findsOneWidget);
    expect(find.text('Open WhatsApp Business'), findsNothing);
  });
}
