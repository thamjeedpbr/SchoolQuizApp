import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// What the phone says about itself, before it is turned into headers.
typedef PhoneDetails = ({String? brand, String? model, String? osVersion});

/// The `X-Device-*` and `X-App-Version` headers, which tell support which phone a
/// family is signed in on. The contract is in the backend's `docs/api.md`.
///
/// Make, model, system and app version only - never an id, a serial number or the
/// name the owner gave the phone. Values are percent-encoded, since a header cannot
/// carry every character a model name can; one that is not known is left out.
///
/// Never throws, and gives up on a lookup after [wait]: requests wait for this.
Future<Map<String, String>> readDeviceHeaders({
  bool web = kIsWeb,
  Future<PhoneDetails> Function() phone = _readPhone,
  Future<String?> Function() appVersion = _readAppVersion,
  Duration wait = const Duration(seconds: 2),
}) async {
  final platform = switch (defaultTargetPlatform) {
    TargetPlatform.android => 'android',
    TargetPlatform.iOS => 'ios',
    _ => null,
  };
  // The backend reads a browser from its User-Agent.
  if (web || platform == null) return const {};

  Future<T?> attempt<T>(Future<T?> Function() read) async {
    try {
      return await read().timeout(wait);
    } catch (_) {
      return null;
    }
  }

  // Apart, so that one failing does not lose the other.
  final (details, version) = await (attempt(phone), attempt(appVersion)).wait;

  final headers = <String, String>{};
  void add(String name, String? value) {
    final text = value?.trim() ?? '';
    // Android's own word for a value the maker left blank is "unknown".
    if (text.isEmpty || text.toLowerCase() == 'unknown') return;
    headers[name] = Uri.encodeComponent(text);
  }

  add('X-Device-Platform', platform);
  add('X-Device-Brand', details?.brand);
  add('X-Device-Model', details?.model);
  add('X-Device-OS-Version', details?.osVersion);
  add('X-App-Version', version);
  return headers;
}

Future<PhoneDetails> _readPhone() async {
  final plugin = DeviceInfoPlugin();
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    final ios = await plugin.iosInfo;
    // modelName is "iPhone 15", where utsname.machine is "iPhone15,4".
    return (brand: 'Apple', model: ios.modelName, osVersion: ios.systemVersion);
  }
  // Android has no marketing name to ask for: many makers give a code ("SM-A145F").
  final android = await plugin.androidInfo;
  return (brand: android.brand, model: android.model, osVersion: android.version.release);
}

Future<String?> _readAppVersion() async => (await PackageInfo.fromPlatform()).version;
