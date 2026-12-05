import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The sounds the app makes: right, wrong, and a level-up fanfare.
///
/// Synthesised at start-up rather than shipped as files, exactly like the web
/// app's Web Audio version: the same notes, a short attack and a long
/// exponential decay so each reads as a chime rather than a beep.
class Sound extends ChangeNotifier {
  Sound(this._prefs) : enabled = _prefs.getString(_key) != 'off';

  static const _key = 'sq.sound';
  static const _rate = 22050;

  final SharedPreferences _prefs;
  bool enabled;

  final AudioPlayer _player = AudioPlayer()..setReleaseMode(ReleaseMode.stop);

  late final Uint8List _correct = _render([
    (523.25, 0.0, 0.18, 0.16),
    (659.25, 0.07, 0.18, 0.16),
    (783.99, 0.14, 0.2, 0.16),
    (1046.5, 0.21, 0.32, 0.13),
  ]);

  late final Uint8List _wrong = _render([
    (311.13, 0.0, 0.16, 0.11),
    (261.63, 0.1, 0.26, 0.11),
  ]);

  late final Uint8List _levelUp = _render([
    (523.25, 0.0, 0.16, 0.16),
    (659.25, 0.1, 0.16, 0.16),
    (783.99, 0.2, 0.16, 0.16),
    (1046.5, 0.32, 0.7, 0.12),
    (1318.51, 0.32, 0.7, 0.08),
    (1567.98, 0.32, 0.8, 0.06),
  ]);

  void toggle() {
    enabled = !enabled;
    _prefs.setString(_key, enabled ? 'on' : 'off');
    notifyListeners();
  }

  /// A rising major arpeggio - C, E, G, C. Unmistakably "yes".
  void correct() => _play(_correct);

  /// Two low notes falling a tone. Deliberately soft.
  void wrong() => _play(_wrong);

  void levelUp() => _play(_levelUp);

  Future<void> _play(Uint8List bytes) async {
    if (!enabled) return;
    try {
      await _player.stop();
      await _player.play(BytesSource(bytes, mimeType: 'audio/wav'), volume: 0.9);
    } catch (_) {
      // Sound is a nicety; never let it break answering.
    }
  }

  /// Renders (frequency, start, duration, peak) notes into a 16-bit mono WAV.
  static Uint8List _render(List<(double, double, double, double)> notes) {
    var end = 0.0;
    for (final n in notes) {
      end = math.max(end, n.$2 + n.$3 + 0.02);
    }
    final count = (end * _rate).ceil();
    final samples = Float64List(count);

    for (final (freq, start, duration, peak) in notes) {
      final s0 = (start * _rate).floor();
      final len = (duration * _rate).floor();
      const attack = 0.015;
      for (var i = 0; i < len && s0 + i < count; i++) {
        final t = i / _rate;
        double gain;
        if (t < attack) {
          gain = 0.0001 * math.pow(peak / 0.0001, t / attack);
        } else {
          final k = (t - attack) / (duration - attack);
          gain = peak * math.pow(0.0001 / peak, k.clamp(0.0, 1.0));
        }
        samples[s0 + i] += math.sin(2 * math.pi * freq * t) * gain;
      }
    }

    final data = ByteData(44 + count * 2);
    void str(int o, String s) {
      for (var i = 0; i < s.length; i++) {
        data.setUint8(o + i, s.codeUnitAt(i));
      }
    }

    str(0, 'RIFF');
    data.setUint32(4, 36 + count * 2, Endian.little);
    str(8, 'WAVE');
    str(12, 'fmt ');
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little);
    data.setUint16(22, 1, Endian.little);
    data.setUint32(24, _rate, Endian.little);
    data.setUint32(28, _rate * 2, Endian.little);
    data.setUint16(32, 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    str(36, 'data');
    data.setUint32(40, count * 2, Endian.little);

    for (var i = 0; i < count; i++) {
      final v = (samples[i] * 32767 * 1.6).round().clamp(-32768, 32767);
      data.setInt16(44 + i * 2, v, Endian.little);
    }

    return data.buffer.asUint8List();
  }
}
