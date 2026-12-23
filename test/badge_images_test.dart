import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file/memory.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hywill/models/models.dart';
import 'package:hywill/services/sound.dart';
import 'package:hywill/widgets/quiz/quiz_badge_unlock.dart';
import 'package:hywill/widgets/quiz/quiz_set_rewards.dart';
import 'package:hywill/widgets/reward/reward_badge_tile.dart';

const _good = 'https://cdn.example.test/badge.png';
const _broken = 'https://cdn.example.test/gone.png';

/// Serves [_good] as a one-pixel PNG and fails everything else.
class _Pictures extends Fake implements BaseCacheManager {
  final _fs = MemoryFileSystem();
  final asked = <String>[];

  @override
  Stream<FileResponse> getFileStream(String url, {String? key, Map<String, String>? headers, bool? withProgress}) async* {
    asked.add(url);
    if (url != _good) throw Exception('404');
    final file = _fs.file('badge.png')
      ..writeAsBytesSync(base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
      ));
    yield FileInfo(file, FileSource.Cache, DateTime(2100), url);
  }
}

class _SilentSound extends Fake with ChangeNotifier implements Sound {
  @override
  Future<void> levelUp() async {}
}

/// Badges and daily rewards can carry an uploaded picture (`icon_url`). It
/// replaces the emoji, which stays for a badge without one or a failed load.
void main() {
  late _Pictures pictures;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CachedNetworkImageProvider.defaultCacheManager = pictures = _Pictures();
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  });

  Map<String, dynamic> json(String? url, {bool withKey = true, bool earned = false, String? icon = '🚗'}) => {
        'id': 1,
        'code': 'RACER',
        'name': 'Racer',
        'icon': icon,
        if (withKey) 'icon_url': url,
        'progress': 3,
        'target': 10,
        'percent': 30,
        'earned': earned,
      };

  final screens = <String, Widget Function(Map<String, dynamic>)>{
    'badge tile': (j) => Center(child: SizedBox(width: 180, child: RewardBadgeTile(badge: BadgeProgress.fromJson(j)))),
    'set summary': (j) => QuizSetRewards(level: null, badges: [EarnedBadge.fromJson(j)]),
    'unlock moment': (j) => QuizBadgeUnlock(badges: [EarnedBadge.fromJson(j)], onClose: () {}),
  };

  Future<void> pump(WidgetTester tester, Widget child, {bool still = true}) async {
    await tester.pumpWidget(ChangeNotifierProvider<Sound>(
      create: (_) => _SilentSound(),
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: const Size(800, 600), disableAnimations: still),
          child: Scaffold(body: child),
        ),
      ),
    ));
    // Decoding a picture is real work, outside the test's fake clock.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// The decoded picture on screen, if there is one.
  Finder picture() => find.byWidgetPredicate((w) => w is RawImage && w.image != null);

  const sizes = {'badge tile': 40.0, 'set summary': 28.0, 'unlock moment': 96.0};

  for (final MapEntry(key: name, value: build) in screens.entries) {
    final size = sizes[name]!;

    group(name, () {
      testWidgets('shows the uploaded picture instead of the emoji', (tester) async {
        await pump(tester, build(json(_good)));

        expect(picture(), findsOneWidget);
        expect(tester.getSize(picture()), Size.square(size));
        expect(find.text('🚗'), findsNothing);
      });

      testWidgets('keeps the emoji without a picture, or from an older API', (tester) async {
        for (final j in [json(null), json(''), json(null, withKey: false)]) {
          await pump(tester, build(j));

          expect(find.text('🚗'), findsOneWidget);
          expect(find.byType(CachedNetworkImage), findsNothing);
        }
        expect(pictures.asked, isEmpty);
      });

      testWidgets('shows a medal when there is neither picture nor emoji', (tester) async {
        await pump(tester, build(json(null, icon: null)));

        expect(find.text('🏅'), findsOneWidget);
      });

      testWidgets('goes back to the emoji, same size, when the picture will not load', (tester) async {
        await pump(tester, build(json(null)));
        final before = tester.getSize(find.text('🚗'));

        await pump(tester, build(json(_broken)));

        expect(pictures.asked, contains(_broken));
        expect(picture(), findsNothing);
        expect(find.text('🚗'), findsOneWidget);
        expect(tester.getSize(find.text('🚗')), before);
      });
    });
  }

  testWidgets('the tile greys out an unearned picture only, and reads the same aloud', (tester) async {
    await pump(tester, screens['badge tile']!(json(_good)));
    expect(find.ancestor(of: picture(), matching: find.byType(ColorFiltered)), findsOneWidget);
    expect(find.bySemanticsLabel('Racer, 3 of 10'), findsOneWidget);

    await pump(tester, screens['badge tile']!(json(_good, earned: true)));
    expect(find.ancestor(of: picture(), matching: find.byType(ColorFiltered)), findsNothing);
    expect(find.bySemanticsLabel('Racer, earned'), findsOneWidget);
  });

  testWidgets('the picture is fetched while the padlock rattles, then drives in', (tester) async {
    await pump(tester, screens['unlock moment']!(json(_good)), still: false);
    expect(find.text('🔒'), findsOneWidget);
    expect(pictures.asked, [_good]);

    // Just after the lock bursts it is still on its way in from the right.
    await tester.pump(const Duration(milliseconds: 1120));
    expect(picture(), findsOneWidget);
    expect(tester.getCenter(picture()).dx, greaterThan(400));

    await tester.pump(const Duration(milliseconds: 1500));
    expect(tester.getCenter(picture()).dx, closeTo(400, 1));
    expect(pictures.asked, [_good]);

    await tester.pumpWidget(const SizedBox());
  });
}
