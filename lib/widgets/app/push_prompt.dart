import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/push_service.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../profile/profile_completion_gate.dart';
import '../ui/ui.dart';
import 'push_card.dart';
import 'welcome_guide.dart';

const pushAskedKey = 'sq.push.asked';

/// When to ask the second time (epoch milliseconds); 0 once that is done.
const pushAskAgainKey = 'sq.push.askAgainAt';

const _askAgainAfter = Duration(days: 7);

int _inAWeek() => DateTime.now().add(_askAgainAfter).millisecondsSinceEpoch;

/// Whether it is time to ask: never asked, or a week since the first time.
bool _isTimeToAsk(SharedPreferences prefs) {
  final now = DateTime.now().millisecondsSinceEpoch;
  // "Not now" on the card keeps its own, longer promise.
  if (now < (prefs.getInt(pushDismissedUntilKey) ?? 0)) return false;
  if (prefs.getBool(pushAskedKey) != true) return true;

  final again = prefs.getInt(pushAskAgainKey);
  if (again == null) {
    // Asked by a version that kept no date: the week starts now.
    prefs.setInt(pushAskAgainKey, _inAWeek()).ignore();
    return false;
  }
  return again != 0 && now >= again;
}

/// Asks about notifications on the home screen after log-in, and once more a week
/// later if they are still off: twice per phone, never more.
///
/// In our own words first: Android's question comes only after "Turn on",
/// because it stops asking after a refusal or two. A refusal there, or turning
/// notifications off, is final; [PushCard] stays in Profile.
///
/// Safe to call again and again. It waits its turn behind the welcome guide,
/// the "complete your profile" gate and anything else over the home screen,
/// and leaves alone a family that has already answered.
Future<void> maybeAskAboutPush(BuildContext context) async {
  final prefs = context.read<SharedPreferences>();
  final auth = context.read<AuthStore>();
  final student = auth.student;

  if (context.read<PushService>().status != PushStatus.off || student == null) return;
  if (prefs.getString(PushService.choiceKey) != null || !_isTimeToAsk(prefs)) return;

  // The account as saved on the phone may not know yet that something is missing.
  await auth.settled();
  if (!context.mounted || !_isTimeToAsk(prefs)) return;

  if (prefs.getBool(welcomeGuideSeenKey) != true || ProfileNeeds.of(auth.account, auth.student).any) return;
  if (ModalRoute.of(context)?.isCurrent != true || Navigator.of(context, rootNavigator: true).canPop()) return;

  final malayalam = student.mediumPreference != 'en';
  prefs.setInt(pushAskAgainKey, prefs.getBool(pushAskedKey) == true ? 0 : _inAWeek()).ignore();
  prefs.setBool(pushAskedKey, true).ignore();
  await showUiSheet<void>(
    context,
    title: malayalam ? 'നോട്ടിഫിക്കേഷൻ വേണോ?' : 'Get notified?',
    builder: (_) => PushPrompt(malayalam: malayalam),
  );
}

/// What the sheet holds.
class PushPrompt extends StatefulWidget {
  const PushPrompt({super.key, required this.malayalam});

  /// The language the student studies in, like the welcome guide.
  final bool malayalam;

  @override
  State<PushPrompt> createState() => _PushPromptState();
}

class _PushPromptState extends State<PushPrompt> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _turnOn() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await context.read<PushService>().enable();
      // Allowed or refused, that was the answer.
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ml = widget.malayalam;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ExcludeSemantics(
          child: Text('🔔', textAlign: TextAlign.center, style: TextStyle(fontSize: 48, height: 1.2)),
        ),
        const SizedBox(height: 12),
        Text(
          ml
              ? 'പുതിയ ബാഡ്ജുകൾ, ലെവലുകൾ, ഞങ്ങളുടെ സന്ദേശങ്ങൾ: എല്ലാം ആപ്പ് തുറക്കാതെ തന്നെ അറിയാം.'
              : 'Hear about badges, new levels and messages from us, even when the app is closed.',
          textAlign: TextAlign.center,
          style: AppText.body(size: 16, weight: FontWeight.w600, color: AppColors.ink700, height: 1.6),
        ),
        const SizedBox(height: 4),
        Text(
          ml ? 'പിന്നീട് വേണ്ടെങ്കിൽ പ്രൊഫൈലിൽ ഓഫ് ചെയ്യാം.' : 'You can turn them off any time in your Profile.',
          textAlign: TextAlign.center,
          style: AppText.body(size: 14, color: AppColors.ink500, height: 1.6),
        ),
        if (_failed) ...[
          const SizedBox(height: 12),
          UiAlert(
            ml
                ? 'ഓൺ ആയില്ല. ഇന്റർനെറ്റ് ഉണ്ടോ എന്ന് നോക്കി വീണ്ടും ശ്രമിക്കുക.'
                : 'That did not work. Check your connection and try again.',
            tone: UiAlertTone.warning,
          ),
        ],
        const SizedBox(height: 20),
        UiButton(
          label: ml ? 'ഓൺ ചെയ്യുക' : 'Turn on',
          size: UiButtonSize.lg,
          block: true,
          loading: _busy,
          onPressed: _turnOn,
        ),
        const SizedBox(height: 8),
        UiButton(
          label: ml ? 'ഇപ്പോൾ വേണ്ട' : 'Not now',
          variant: UiButtonVariant.ghost,
          block: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
