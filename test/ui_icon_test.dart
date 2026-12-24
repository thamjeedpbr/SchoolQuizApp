import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hywill/widgets/ui/ui.dart';

/// A PNG that is not listed in [UiIcon.available] silently shows its emoji, so
/// the list and the folder must name the same icons.
void main() {
  test('every icon file is listed, and every listed icon has a file', () {
    final files = Directory('assets/icons')
        .listSync()
        .map((f) => f.uri.pathSegments.last)
        .where((n) => n.endsWith('.png'))
        .map((n) => n.substring(0, n.length - 4))
        .toSet();

    expect(UiIcon.available, files);
  });
}
