import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../router.dart';
import '../../services/app_update.dart';
import '../../services/push_service.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../profile/profile_completion_gate.dart';
import '../ui/ui.dart';
import 'push_card.dart';

/// "Turn on notifications": a sheet from the bottom, once each time a signed-in
/// family opens the app with them off.
///
/// Opening is a fresh start, or coming back after [awayLongEnough]: a trip to
/// WhatsApp or the phone's settings is not a new opening. If Android put its own
/// question this time, that was the asking and the sheet waits for the next one.
///
/// It never covers a question, a form or another pop-up. It waits for a clear
/// screen instead, looking once a second until it has been shown.
class PushPrompt with WidgetsBindingObserver {
  PushPrompt(this._push, this._auth, this._router, {this.updateAsking});

  final PushService _push;
  final AuthStore _auth;
  final GoRouter _router;

  /// Google Play may be about to put its own "Update available" sheet up.
  final bool Function()? updateAsking;

  static const awayLongEnough = Duration(minutes: 30);
  static const _look = Duration(seconds: 1);

  /// Clear this many looks in a row, so it does not land in the middle of a
  /// screen change or just before the page opens a pop-up of its own.
  static const _calmLooks = 2;

  /// Play answers in a moment or not at all; the sheet does not wait for ever.
  static const _updateLooks = 10;

  /// The sheet is on the screen.
  bool get isOpen => _open;
  bool _open = false;

  Timer? _timer;
  int _calm = 0;
  int _waitedForUpdate = 0;
  DateTime? _leftAt;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _opened();
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _leftAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final left = _leftAt;
      _leftAt = null;
      if (left != null && DateTime.now().difference(left) >= awayLongEnough) _opened();
    }
  }

  void _opened() {
    if (_open) return;
    _calm = 0;
    _waitedForUpdate = 0;
    _timer?.cancel();
    _timer = Timer.periodic(_look, (_) => _tick());
  }

  void _tick() {
    if (!_push.launched) return;
    if (_push.askedByAndroid || _push.status == PushStatus.on || _push.status == PushStatus.unavailable) {
      _timer?.cancel();
      return;
    }

    _calm = _isClear() ? _calm + 1 : 0;
    if (_calm < _calmLooks) return;
    if ((updateAsking?.call() ?? false) && ++_waitedForUpdate <= _updateLooks) return;

    _timer?.cancel();
    _show().ignore();
  }

  bool _isClear() {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return false;
    if (!_auth.isSignedIn || ProfileNeeds.of(_auth.account, _auth.student).any) return false;

    final uri = _router.state.uri;
    // The home screen is about to open a certificate.
    if (!canInterruptForUpdate(uri.path) || uri.queryParameters.containsKey('certificate')) return false;

    // Every pop-up opens on the root navigator, above the pages.
    Route<dynamic>? top;
    rootNavigatorKey.currentState?.popUntil((route) {
      top = route;
      return true;
    });
    return top?.settings is Page;
  }

  Future<void> _show() async {
    final context = rootNavigatorKey.currentContext;
    if (context == null) return;
    _open = true;
    try {
      await showUiSheet<void>(context, title: 'Turn on notifications', builder: (_) => const PushSheet());
    } finally {
      _open = false;
    }
  }
}

/// What the sheet holds. Goes away by itself once notifications are on, also
/// when they were allowed in the phone's settings.
class PushSheet extends StatefulWidget {
  const PushSheet({super.key});

  @override
  State<PushSheet> createState() => _PushSheetState();
}

class _PushSheetState extends State<PushSheet> with PushAction {
  late final PushService _push = context.read<PushService>();

  @override
  void initState() {
    super.initState();
    _push.addListener(_closeWhenOn);
  }

  @override
  void dispose() {
    _push.removeListener(_closeWhenOn);
    super.dispose();
  }

  void _closeWhenOn() {
    if (_push.status != PushStatus.on || !mounted) return;
    _push.removeListener(_closeWhenOn);
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    // Something may have opened above it meanwhile: close this one, not that.
    route.isCurrent ? Navigator.of(context).pop() : Navigator.of(context).removeRoute(route);
  }

  @override
  Widget build(BuildContext context) {
    final blocked = context.watch<PushService>().status == PushStatus.blocked;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(child: UiIcon('notification', size: 88, fallback: Emoji('🔔', size: 56))),
        const SizedBox(height: 12),
        Text(
          'Hear about the Daily Quiz, badges and new levels.',
          textAlign: TextAlign.center,
          style: AppText.body(size: 16, weight: FontWeight.w600, color: AppColors.ink700, height: 1.6),
        ),
        if (blocked) ...[
          const SizedBox(height: 4),
          Text(
            "Tap Turn on, then allow notifications in your phone's settings.",
            textAlign: TextAlign.center,
            style: AppText.body(size: 14, color: AppColors.ink500, height: 1.6),
          ),
        ],
        if (failed) ...[
          const SizedBox(height: 8),
          const PushFailedText(textAlign: TextAlign.center),
        ],
        const SizedBox(height: 20),
        UiButton(
          label: 'Turn on',
          size: UiButtonSize.lg,
          block: true,
          loading: busy,
          onPressed: () => run(blocked ? _push.openSettings : _push.enable),
        ),
        const SizedBox(height: 8),
        UiButton(
          label: 'Not now',
          variant: UiButtonVariant.ghost,
          block: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
