// Ports of `useAutoSubmit.ts` and `useSetTimer.ts`.

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';

/// Sending the answer once an option is chosen.
///
/// `delayMs` of 0 - the default - submits on the tap itself. A positive delay
/// reinstates a pause with a visible countdown, a window to correct a mis-tap.
///
/// Only for types where ONE tap completes the answer: a timer that fired while
/// a child was still typing a blank would submit half an answer.
class AutoSubmit extends ChangeNotifier {
  AutoSubmit(this.delayMs);

  final int delayMs;

  static const _oneTapTypes = {QuestionType.mcq, QuestionType.trueFalse, QuestionType.imageIdentify};

  /// 0 while idle, climbing to 1 as the pause runs out.
  double progress = 0;
  bool running = false;

  /// Set when the child cancels: this question then waits for a deliberate tap.
  bool cancelled = false;

  Timer? _tick;
  DateTime _startedAt = DateTime.now();
  VoidCallback? _onElapsed;
  bool _disposed = false;

  bool supports(String type) => _oneTapTypes.contains(type);

  void stop() {
    _tick?.cancel();
    _tick = null;
    final changed = running || progress != 0;
    running = false;
    progress = 0;
    _onElapsed = null;
    if (changed) _notify();
  }

  /// (Re)starts the pause. Choosing a different option restarts the clock.
  void start(VoidCallback action) {
    stop();
    if (cancelled) return;

    // No pause: submit on the tap.
    if (delayMs <= 0) {
      action();
      return;
    }

    _onElapsed = action;
    _startedAt = DateTime.now();
    running = true;
    _notify();

    _tick = Timer.periodic(const Duration(milliseconds: 40), (_) {
      final elapsed = DateTime.now().difference(_startedAt).inMilliseconds;
      progress = (elapsed / delayMs).clamp(0.0, 1.0);
      _notify();

      if (elapsed >= delayMs) {
        final fire = _onElapsed;
        stop();
        fire?.call();
      }
    });
  }

  /// Stops the clock for this question and leaves the child in manual control.
  void cancel() {
    cancelled = true;
    stop();
    _notify();
  }

  /// A new question starts fresh, including forgiving an earlier cancel.
  void reset() {
    cancelled = false;
    stop();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _disposed = true;
    super.dispose();
  }
}

/// The clock on a timed run: one minute for a set of five questions.
///
/// On the device, honestly so - nothing about a time limit exists in the API.
/// Wall-clock arithmetic rather than counting ticks, so a backgrounded app
/// cannot quietly gain twenty seconds.
class SetTimer extends ChangeNotifier {
  SetTimer(int seconds)
      : total = seconds * 1000,
        remainingMs = seconds * 1000;

  final int total;
  int remainingMs;
  bool running = false;

  Timer? _tick;
  DateTime _endsAt = DateTime.now();
  VoidCallback? _onElapsed;
  bool _disposed = false;

  /// Whole seconds left, which is what the child reads.
  int get remaining => (remainingMs / 1000).ceil();

  /// 1 at the start, 0 at the buzzer.
  double get fraction => total > 0 ? remainingMs / total : 0;

  /// The last ten seconds.
  bool get urgent => running && remainingMs <= 10000;

  void stop() {
    _tick?.cancel();
    _tick = null;
    running = false;
    _onElapsed = null;
    _notify();
  }

  /// Stops the clock and puts a full minute back on it.
  void reset() {
    stop();
    remainingMs = total;
    _notify();
  }

  void start(VoidCallback action) {
    reset();

    _onElapsed = action;
    _endsAt = DateTime.now().add(Duration(milliseconds: total));
    running = true;
    _notify();

    _tick = Timer.periodic(const Duration(milliseconds: 100), (_) {
      final left = _endsAt.difference(DateTime.now()).inMilliseconds;
      remainingMs = left < 0 ? 0 : left;
      _notify();

      if (remainingMs == 0) {
        final fire = _onElapsed;
        stop();
        fire?.call();
      }
    });
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _disposed = true;
    super.dispose();
  }
}
