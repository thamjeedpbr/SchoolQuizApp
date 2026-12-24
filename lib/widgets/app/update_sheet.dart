import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../router.dart';
import '../../services/app_update.dart';
import '../../services/play_closed.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../ui/ui.dart';
import 'push_card.dart' show PushAction;

/// The compulsory update: while Google Play has a newer version, a sheet from
/// the bottom that only "Update" answers.
///
/// It waits for a clear screen, never landing on a question, a form or another
/// pop-up, and looks once a second for as long as the update is needed. So it
/// also comes back when something moved the screen from under it, such as a
/// tapped notification.
class UpdatePrompt {
  UpdatePrompt(this._update, this._auth, this._router);

  final AppUpdate _update;
  final AuthStore _auth;
  final GoRouter _router;

  static const _look = Duration(seconds: 1);

  /// Clear this many looks in a row: not in the middle of a screen change, and
  /// after a quiz there is time to see how it went.
  static const _calmLooks = 2;
  static const _calmLooksAfterQuiz = 5;

  Timer? _timer;
  int _calm = 0;
  ModalRoute<dynamic>? _sheet;

  void start() {
    _update.addListener(_changed);
    _changed();
  }

  void dispose() {
    _update.removeListener(_changed);
    _timer?.cancel();
  }

  void _changed() {
    if (_update.needed) {
      _timer ??= Timer.periodic(_look, (_) => _tick());
      return;
    }
    _timer?.cancel();
    _timer = null;
    _calm = 0;
    _close();
  }

  void _tick() {
    if (_sheet?.isCurrent ?? false) return;

    final path = _router.state.uri.path;
    final afterQuiz = path == '/app/play' && (playAtRest?.call() ?? false);
    final clear = (afterQuiz || canInterruptForUpdate(path)) && screenIsClear(_router);
    _calm = clear ? _calm + 1 : 0;
    if (_calm < (afterQuiz ? _calmLooksAfterQuiz : _calmLooks)) return;

    _calm = 0;
    _close(); // A page opened over it: bring it to the front.
    _show();
  }

  void _show() {
    final context = rootNavigatorKey.currentContext;
    if (context == null) return;

    // The language the student studies in, like the welcome guide.
    final student = _auth.student;
    final malayalam = student != null && student.mediumPreference != 'en';
    showUiSheet<void>(
      context,
      title: malayalam ? 'പുതിയ പതിപ്പ് എത്തി!' : 'A new version is here!',
      dismissible: false,
      builder: (sheet) {
        _sheet = ModalRoute.of(sheet);
        return UpdateSheet(update: _update.update, malayalam: malayalam);
      },
    ).ignore();
  }

  void _close() {
    final sheet = _sheet;
    _sheet = null;
    if (sheet == null || !sheet.isActive) return;
    sheet.isCurrent ? sheet.navigator?.pop() : sheet.navigator?.removeRoute(sheet);
  }
}

/// What the sheet holds.
class UpdateSheet extends StatefulWidget {
  const UpdateSheet({super.key, required this.update, required this.malayalam});

  final Future<void> Function() update;
  final bool malayalam;

  @override
  State<UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends State<UpdateSheet> with PushAction {
  /// Play does not always say how its update ended. The button must not wait
  /// for ever: nothing else on this sheet can be tapped.
  static const _tryAgainAfter = Duration(seconds: 8);
  Timer? _tryAgain;

  @override
  void dispose() {
    _tryAgain?.cancel();
    super.dispose();
  }

  void _start() {
    _tryAgain?.cancel();
    _tryAgain = Timer(_tryAgainAfter, () => setState(() => busy = false));
    run(widget.update).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final ml = widget.malayalam;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(child: UiIcon('updates', size: 88, fallback: Emoji('🚀', size: 56))),
        const SizedBox(height: 12),
        Text(
          ml ? 'തുടർന്ന് കളിക്കാൻ Hywill അപ്ഡേറ്റ് ചെയ്യൂ.' : 'Please update Hywill to keep playing.',
          textAlign: TextAlign.center,
          style: AppText.body(size: 16, weight: FontWeight.w600, color: AppColors.ink700, height: 1.6),
        ),
        const SizedBox(height: 4),
        Text(
          ml ? 'നിങ്ങളുടെ പോയിന്റും ബാഡ്ജും അവിടെത്തന്നെ ഉണ്ടാകും.' : 'Your points and badges stay safe.',
          textAlign: TextAlign.center,
          style: AppText.body(size: 14, color: AppColors.ink500, height: 1.6),
        ),
        if (failed) ...[
          const SizedBox(height: 8),
          Text(
            ml
                ? 'അത് ശരിയായില്ല. ഇന്റർനെറ്റ് ഉണ്ടോ എന്ന് നോക്കി വീണ്ടും ശ്രമിക്കൂ.'
                : 'That did not work. Check your connection and try again.',
            textAlign: TextAlign.center,
            style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.wrong600),
          ),
        ],
        const SizedBox(height: 20),
        UiButton(
          label: ml ? 'അപ്ഡേറ്റ് ചെയ്യൂ' : 'Update',
          size: UiButtonSize.lg,
          block: true,
          loading: busy,
          onPressed: _start,
        ),
      ],
    );
  }
}
