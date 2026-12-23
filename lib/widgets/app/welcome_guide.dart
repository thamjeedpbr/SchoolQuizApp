import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../router.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../app_header/greeting_mascot.dart';
import '../ui/ui.dart';

const welcomeGuideSeenKey = 'sq.guide_seen';

/// "New here?" (`AppWelcomeGuide.vue`) - shown once on the home screen, the
/// first time the app is opened on this device, with one button that leads to
/// the tutorial. However it is closed, it does not come back: the tutorial
/// stays in Profile.
///
/// True when it is on its way to the tutorial, so nothing else should open here.
Future<bool> maybeShowWelcomeGuide(BuildContext context) async {
  final prefs = context.read<SharedPreferences>();
  final student = context.read<AuthStore>().student;

  // An account with no student yet has that to set up first.
  if (student == null || prefs.getBool(welcomeGuideSeenKey) == true) return false;

  final wantsTutorial = await showUiSheet<bool>(
    context,
    title: student.mediumPreference == 'en' ? 'Welcome!' : 'സ്വാഗതം!',
    builder: (_) => WelcomeGuide(malayalam: student.mediumPreference != 'en', gender: student.gender),
  );

  await prefs.setBool(welcomeGuideSeenKey, true);
  if (wantsTutorial != true || !context.mounted) return false;
  openPath(context, '/app/tutorial');
  return true;
}

/// What the sheet holds. Pops `true` for "show me", `false` for "not now".
class WelcomeGuide extends StatelessWidget {
  const WelcomeGuide({super.key, required this.malayalam, this.gender});

  /// The language the student studies in, like the tutorial itself.
  final bool malayalam;
  final String? gender;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: AppGreetingMascot(gender: gender)),
        const SizedBox(height: 12),
        Text(
          malayalam
              ? 'ആപ്പ് എങ്ങനെ ഉപയോഗിക്കാം എന്ന് എളുപ്പത്തിൽ പഠിക്കാം.'
              : 'Let us show you how to use the app. It is quick and easy.',
          textAlign: TextAlign.center,
          style: AppText.body(size: 16, weight: FontWeight.w600, color: AppColors.ink700, height: 1.6),
        ),
        const SizedBox(height: 4),
        Text(
          malayalam ? 'പിന്നീട് കാണണോ? പ്രൊഫൈലിൽ Tutorial ഉണ്ട്.' : 'Want it later? Find Tutorial in your Profile.',
          textAlign: TextAlign.center,
          style: AppText.body(size: 14, color: AppColors.ink500, height: 1.6),
        ),
        const SizedBox(height: 20),
        UiButton(
          label: malayalam ? 'എങ്ങനെ ഉപയോഗിക്കാം?' : 'Show me how',
          size: UiButtonSize.lg,
          block: true,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        const SizedBox(height: 8),
        UiButton(
          label: malayalam ? 'ഇപ്പോൾ വേണ്ട' : 'Not now',
          variant: UiButtonVariant.ghost,
          block: true,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    );
  }
}
