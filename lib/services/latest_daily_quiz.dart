import 'package:material_ui/material_ui.dart';

import '../models/models.dart';

/// Today's quiz as the play screen last saw it. Set there on every load and
/// answer, so a tile sitting under that screen is right when the child comes
/// back, whichever way they opened the quiz, without asking the server again.
final latestDailyQuiz = ValueNotifier<DailyQuiz?>(null);
