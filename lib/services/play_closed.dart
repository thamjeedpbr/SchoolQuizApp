import 'dart:async';

import 'package:flutter/foundation.dart';

/// Ticks each time the play screen closes. The screens under it stay mounted
/// while a child plays, so the ones showing points or progress listen and
/// reload - the web gets this for free by opening the page afresh.
final playClosed = ValueNotifier<int>(0);

/// Called from `dispose`, when the widget tree is locked: tell them just after.
void announcePlayClosed() => scheduleMicrotask(() => playClosed.value++);

/// Set by the open play screen: true between quizzes - at a set's summary or
/// the finish line, never with a question up or a clock running.
bool Function()? playAtRest;
