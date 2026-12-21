// `composables/usePhoneVerification.ts` - proving a phone number, by whichever
// method the admin switched on.
//
// `off`      - nothing to prove.
// `otp`      - we send a six-digit code on WhatsApp; the child types it in.
// `whatsapp` - the child opens WhatsApp and sends us a ready-made message; we
//              poll until the server has seen it arrive from their number.
//
// A finished verification is a `reference` that is SPENT on exactly one thing.

import '../api/api_client.dart';
import '../models/models.dart';

class PhoneVerificationStart {
  PhoneVerificationStart({required this.reference, required this.method, this.waNumber, this.waText, this.waUrl});

  final String reference;

  /// `otp` or `whatsapp`.
  final String method;

  /// `whatsapp` only: the number to message, the text, and a wa.me link.
  final String? waNumber;
  final String? waText;
  final String? waUrl;

  factory PhoneVerificationStart.fromJson(Map<String, dynamic> j) {
    final wa = asMap(j['whatsapp']);
    return PhoneVerificationStart(
      reference: asStr(j['reference']) ?? '',
      method: asStr(j['method']) ?? 'otp',
      waNumber: asStr(wa?['number']),
      waText: asStr(wa?['text']),
      waUrl: asStr(wa?['url']),
    );
  }
}

class PhoneVerification {
  PhoneVerification(this.api);
  final ApiClient api;

  /// Read once per screen that needs it: the admin changes this perhaps once a year.
  String? _method;

  /// `off` | `otp` | `whatsapp`. Unknown is treated as off.
  Future<String> method() async {
    final known = _method;
    if (known != null) return known;
    try {
      final data = asMap(await api.get('auth/phone-method', anonymous: true));
      return _method = asStr(data?['method']) ?? 'off';
    } catch (_) {
      return 'off';
    }
  }

  /// [purpose]: `register` (also used to prove a number added later) or `login`.
  Future<PhoneVerificationStart> start(String phone, String purpose) async => PhoneVerificationStart.fromJson(
    asMap(await api.post('auth/phone/start', body: {'phone': phone, 'purpose': purpose}, anonymous: true)) ?? const {},
  );

  Future<void> verifyCode(String reference, String code) =>
      api.post('auth/phone/verify', body: {'reference': reference, 'code': code}, anonymous: true);

  /// `pending` | `verified` | `used` | `expired`.
  Future<String> status(String reference) async =>
      asStr(asMap(await api.get('auth/phone/$reference', anonymous: true))?['status']) ?? 'pending';
}
