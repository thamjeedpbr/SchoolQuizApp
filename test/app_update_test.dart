import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hywill/services/app_update.dart';
import 'package:hywill/widgets/app/app_shell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('de.ffuf.in_app_update/methods');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<String> calls;

  /// Stands in for Google Play.
  void play({int availability = 2, int installStatus = 0, int version = 10003, String? startError}) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'checkForUpdate') {
        return {
          'updateAvailability': availability,
          'immediateAllowed': true,
          'flexibleAllowed': true,
          'availableVersionCode': version,
          'installStatus': installStatus,
          'packageName': 'com.hywill.learning',
          'updatePriority': 0,
        };
      }
      if (call.method == 'startFlexibleUpdate' && startError != null) throw PlatformException(code: startError);
      return null;
    });
  }

  Future<AppUpdate> build({bool canInterrupt = true}) async =>
      AppUpdate(await SharedPreferences.getInstance(), canInterrupt: () => canInterrupt);

  setUp(() {
    calls = [];
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('does nothing when the app is current', () async {
    play(availability: 1);
    final update = await build();
    await update.check();
    expect(calls, ['checkForUpdate']);
    expect(update.ready, isFalse);
  });

  test('downloads a new version, then is ready to restart', () async {
    play();
    final update = await build();
    await update.check();
    expect(calls, ['checkForUpdate', 'startFlexibleUpdate']);
    expect(update.ready, isTrue);
  });

  test('a download finished before the app was closed is offered again', () async {
    play(availability: 3, installStatus: 11);
    final update = await build();
    await update.check();
    expect(calls, ['checkForUpdate']);
    expect(update.ready, isTrue);
  });

  test('a no is respected for that version, but not for the next one', () async {
    play(startError: 'USER_DENIED_UPDATE');
    final update = await build();
    await update.check();
    expect(update.ready, isFalse);

    calls.clear();
    await update.check();
    expect(calls, ['checkForUpdate']);

    play(version: 10004);
    calls.clear();
    await update.check();
    expect(calls, contains('startFlexibleUpdate'));
  });

  test('a failure is silent and can be tried again', () async {
    play(startError: 'Error during installation');
    final update = await build();
    await update.check();
    expect(update.ready, isFalse);

    play();
    await update.check();
    expect(update.ready, isTrue);
  });

  test('never asks or installs while it would interrupt', () async {
    play();
    final asking = await build(canInterrupt: false);
    await asking.check();
    expect(calls, ['checkForUpdate']);

    play(installStatus: 11);
    await asking.check();
    calls.clear();
    asking.didChangeAppLifecycleState(AppLifecycleState.paused);
    expect(calls, isEmpty);
  });

  test('installs when the app goes to the background', () async {
    play();
    final update = await build();
    await update.check();
    calls.clear();
    update.didChangeAppLifecycleState(AppLifecycleState.paused);
    await Future<void>.delayed(Duration.zero);
    expect(calls, ['completeFlexibleUpdate']);
  });

  test('quizzes, help desk messages and sign-in forms are protected', () {
    for (final path in ['/app/play', '/app/help/new', '/app/help/12', '/auth/register']) {
      expect(canInterruptForUpdate(path), isFalse, reason: path);
    }
    for (final path in ['/app', '/app/quizzes', '/app/help', '/app/profile']) {
      expect(canInterruptForUpdate(path), isTrue, reason: path);
    }
  });

  testWidgets('the restart card appears only when ready, and restarts', (tester) async {
    play();
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final update = await build();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: update,
        child: const MaterialApp(home: Scaffold(bottomNavigationBar: UpdateReadyCard())),
      ),
    );
    expect(find.text('Restart'), findsNothing);

    await tester.runAsync(update.check);
    await tester.pump();
    calls.clear();
    await tester.tap(find.text('Restart'));
    await tester.pump(const Duration(seconds: 1));
    expect(calls, ['completeFlexibleUpdate']);
    expect(tester.takeException(), isNull);
  });
}
