// Which WhatsApp apps a phone has, and opening a chosen one.
//
// A family with both WhatsApp and WhatsApp Business has to send our message
// from the one that uses the number they typed. Neither app tells anybody
// which number it is signed in with, so the child chooses; this only decides
// whether there is a choice to offer.
//
// Android only (MainActivity, channel `hywill/whatsapp`). Elsewhere - iPhone,
// or if the channel fails - the answer is "no choice", and the ordinary
// wa.me link opens whichever app the phone picks.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum WhatsAppApp {
  whatsapp('com.whatsapp', 'WhatsApp'),
  business('com.whatsapp.w4b', 'WhatsApp Business');

  const WhatsAppApp(this.package, this.label);
  final String package;
  final String label;
}

class WhatsAppApps {
  const WhatsAppApps();

  static const _channel = MethodChannel('hywill/whatsapp');

  /// The installed ones, WhatsApp first. Empty when it cannot be told.
  Future<List<WhatsAppApp>> installed() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return const [];
    try {
      final packages = await _channel.invokeListMethod<String>('installed') ?? const [];
      return [
        for (final app in WhatsAppApp.values)
          if (packages.contains(app.package)) app,
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Opens [app] with the message written, to [number] (digits, with country
  /// code). False when it could not be opened.
  Future<bool> open(WhatsAppApp app, {required String? number, required String text}) async {
    final uri = Uri(
      scheme: 'whatsapp',
      host: 'send',
      queryParameters: {if (number != null && number.isNotEmpty) 'phone': number, 'text': text},
    );
    try {
      return await _channel.invokeMethod<bool>('open', {'package': app.package, 'url': uri.toString()}) ?? false;
    } catch (_) {
      return false;
    }
  }
}
