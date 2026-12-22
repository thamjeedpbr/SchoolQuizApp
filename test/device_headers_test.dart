import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:hywill/api/api_client.dart';
import 'package:hywill/services/device_headers.dart';

void main() {
  late List<http.BaseRequest> sent;

  setUp(() {
    sent = [];
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  ApiClient apiWith(Future<Map<String, String>>? headers, {String? Function()? token}) => ApiClient(
    tokenProvider: token ?? () => 't',
    deviceHeaders: headers,
    httpClient: MockClient((request) async {
      sent.add(request);
      return http.Response('{"success":true,"data":{"ok":true}}', 200);
    }),
  );

  Future<PhoneDetails> redmi() async => (brand: 'Xiaomi', model: 'Redmi Note 12 പ്രോ', osVersion: '14');
  Future<String?> version() async => '1.0.14';

  test('every kind of request carries the headers, percent-encoded', () async {
    final api = apiWith(readDeviceHeaders(phone: redmi, appVersion: version));

    await api.post('auth/login', body: {'login': 'a'}, anonymous: true);
    await api.post('devices', body: {'token': 'x'});
    await api.get('auth/me');
    await api.multipart('support/tickets', fields: {'message': 'hi'});

    expect(sent, hasLength(4));
    for (final request in sent) {
      expect(request.headers, containsPair('X-Device-Platform', 'android'));
      expect(request.headers, containsPair('X-Device-Brand', 'Xiaomi'));
      expect(request.headers['X-Device-Model'], startsWith('Redmi%20Note%2012%20%E0%B4'));
      expect(Uri.decodeComponent(request.headers['X-Device-Model']!), 'Redmi Note 12 പ്രോ');
      expect(request.headers, containsPair('X-Device-OS-Version', '14'));
      expect(request.headers, containsPair('X-App-Version', '1.0.14'));
    }
  });

  test('an iPhone says so', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final headers = await readDeviceHeaders(
      phone: () async => (brand: 'Apple', model: 'iPhone 15', osVersion: '18.1'),
      appVersion: version,
    );
    expect(headers, {
      'X-Device-Platform': 'ios',
      'X-Device-Brand': 'Apple',
      'X-Device-Model': 'iPhone%2015',
      'X-Device-OS-Version': '18.1',
      'X-App-Version': '1.0.14',
    });
  });

  test('a value that is not known is left out', () async {
    final headers = await readDeviceHeaders(
      phone: () async => (brand: 'unknown', model: ' ', osVersion: null),
      appVersion: version,
    );
    expect(headers, {'X-Device-Platform': 'android', 'X-App-Version': '1.0.14'});
  });

  test('a browser sends none', () async {
    expect(await readDeviceHeaders(web: true, phone: redmi, appVersion: version), isEmpty);
  });

  test('a failed lookup loses only its own headers, and requests still go', () async {
    final api = apiWith(readDeviceHeaders(phone: () async => throw StateError('no plugin'), appVersion: version));
    expect(await api.get('auth/me'), {'ok': true});
    expect(sent.single.headers, containsPair('X-App-Version', '1.0.14'));
    expect(sent.single.headers, isNot(contains('X-Device-Model')));
  });

  test('a lookup that never answers is given up on', () async {
    final api = apiWith(readDeviceHeaders(
      phone: () => Completer<PhoneDetails>().future,
      appVersion: () => Completer<String?>().future,
      wait: const Duration(milliseconds: 20),
    ));
    expect(await api.get('auth/me'), {'ok': true});
    expect(sent.single.headers, containsPair('X-Device-Platform', 'android'));
  });

  test('headers that fail outright do not fail the request', () async {
    final failed = Future<Map<String, String>>.error(StateError('broken'))..ignore();
    expect(await apiWith(failed).get('auth/me'), {'ok': true});
  });

  test('signing out while the headers are read does not lose the token', () async {
    final headers = Completer<Map<String, String>>();
    String? token = 'mine';
    final request = apiWith(headers.future, token: () => token).del('devices');
    token = null;
    headers.complete(const {});
    await request;
    expect(sent.single.headers, containsPair('Authorization', 'Bearer mine'));
  });
}
