import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Ticks once a second towards [endsAt] (an ISO time from the server) and
/// rebuilds with what is left. [onEnded] runs once, when it reaches zero.
class Countdown extends StatefulWidget {
  const Countdown({super.key, required this.endsAt, required this.builder, this.onEnded});
  final String endsAt;
  final Widget Function(BuildContext context, Duration left) builder;
  final VoidCallback? onEnded;

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? _timer;
  Duration _left = Duration.zero;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(Countdown old) {
    super.didUpdateWidget(old);
    if (old.endsAt != widget.endsAt) _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Duration _remaining() {
    final end = DateTime.tryParse(widget.endsAt);
    if (end == null) return Duration.zero;
    final left = end.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  void _start() {
    _timer?.cancel();
    _left = _remaining();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _left = _remaining());
      if (_left == Duration.zero) {
        timer.cancel();
        widget.onEnded?.call();
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _left);
}

String twoDigits(int n) => n.toString().padLeft(2, '0');
