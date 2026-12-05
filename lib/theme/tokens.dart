import 'package:material_ui/material_ui.dart';

/// Design tokens, mirrored one-for-one from the Nuxt app's `main.css` `@theme`.
///
/// Every colour, radius and shadow the app uses is named here. Widgets refer to
/// these names, never to a raw hex - the same rule as the web app's
/// docs/design-system.md:
///
///   brand   Purple         #7C4DEE  headers, navigation, branded surfaces
///   pink    Accent Pink    #FF3D9A  primary buttons, active states, key actions
///   accent  Golden Yellow  #FFC857  coins, stars, rewards, achievement
///
/// Green and red are reserved for answer feedback.
abstract final class AppColors {
  // Brand purple
  static const brand50 = Color(0xFFF5F1FF);
  static const brand100 = Color(0xFFEDE7FE);
  static const brand200 = Color(0xFFDDD1FC);
  static const brand300 = Color(0xFFC4AEF9);
  static const brand400 = Color(0xFFA585F5);
  static const brand500 = Color(0xFF8B5CF6);
  static const brand600 = Color(0xFF7C4DEE);
  static const brand700 = Color(0xFF6A3AD8);
  static const brand800 = Color(0xFF562CB0);
  static const brand900 = Color(0xFF3F1F82);

  // Accent pink
  static const pink50 = Color(0xFFFFF1F7);
  static const pink100 = Color(0xFFFFE0EE);
  static const pink200 = Color(0xFFFFB8D6);
  static const pink300 = Color(0xFFFF8BBD);
  static const pink400 = Color(0xFFFF5EA6);
  static const pink500 = Color(0xFFFF3D9A);
  static const pink600 = Color(0xFFE62A83);
  static const pink700 = Color(0xFFC01F6C);

  // Golden yellow
  static const accent300 = Color(0xFFFFDB8E);
  static const accent400 = Color(0xFFFFC857);
  static const accent500 = Color(0xFFFFB02E);
  static const accent600 = Color(0xFFFF9F1C);

  // Answer feedback - only ever these two
  static const correct50 = Color(0xFFEEFAF1);
  static const correct200 = Color(0xFFB6ECC4);
  static const correct500 = Color(0xFF34C759);
  static const correct600 = Color(0xFF28A648);
  static const correct700 = Color(0xFF1F843A);

  static const wrong50 = Color(0xFFFFF1F1);
  static const wrong200 = Color(0xFFFFC9CA);
  static const wrong500 = Color(0xFFFF4D4F);
  static const wrong600 = Color(0xFFE03638);
  static const wrong700 = Color(0xFFB82A2C);

  // Information
  static const info50 = Color(0xFFEEF6FD);
  static const info500 = Color(0xFF65BCFF);
  static const info600 = Color(0xFF4A90E2);
  static const info700 = Color(0xFF3A76BD);

  static const teal500 = Color(0xFF00C2A8);

  // Neutrals
  static const ink50 = Color(0xFFFBFAFF);
  static const ink100 = Color(0xFFF5F1FF);
  static const ink200 = Color(0xFFE5E7EB);
  static const ink300 = Color(0xFFD1D5DB);
  static const ink400 = Color(0xFF9CA3AF);
  static const ink500 = Color(0xFF6B7280);
  static const ink600 = Color(0xFF565D69);
  static const ink700 = Color(0xFF43484F);
  static const ink800 = Color(0xFF2D2D2D);
  static const ink900 = Color(0xFF1C1C1C);

  // Per-quiz-type colours
  static const quizMcq = Color(0xFF65BCFF);
  static const quizPhoto = Color(0xFF34C759);
  static const quizTrueFalse = Color(0xFFFFC857);
  static const quizMatch = Color(0xFF8B5CF6);
  static const quizBlank = Color(0xFFFF3D9A);

  static const white = Color(0xFFFFFFFF);

  /// The page background - flat Light Lavender, as `body` in main.css.
  static const page = brand50;
}

/// The three brand gradients, and only three.
abstract final class AppGradients {
  static const primary = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF7C4DEE), Color(0xFFFF3D9A)],
  );
  static const warm = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFC857), Color(0xFFFF9F1C)],
  );
  static const cool = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF8B5CF6), Color(0xFF4A90E2)],
  );
}

abstract final class AppRadii {
  /// `rounded-card` - 1.25rem.
  static const double card = 20;
  static const double xl2 = 16; // rounded-2xl
  static const double xl3 = 24; // rounded-3xl
  static const double pill = 999;

  static final cardBorder = BorderRadius.circular(card);
  static final pillBorder = BorderRadius.circular(pill);
}

abstract final class AppShadows {
  /// `shadow-card` - 0 4px 24px -8px rgb(45 45 45 / 0.12)
  static const card = [
    BoxShadow(
      color: Color(0x1F2D2D2D),
      offset: Offset(0, 4),
      blurRadius: 24,
      spreadRadius: -8,
    ),
  ];

  /// `shadow-lift` - 0 12px 32px -12px rgb(124 77 238 / 0.35)
  static const lift = [
    BoxShadow(
      color: Color(0x597C4DEE),
      offset: Offset(0, 12),
      blurRadius: 32,
      spreadRadius: -12,
    ),
  ];

  static const sm = [
    BoxShadow(color: Color(0x14000000), offset: Offset(0, 1), blurRadius: 3),
  ];
}

/// Type. Display = Baloo 2 (headings, numbers); body = Manrope.
abstract final class AppText {
  static const displayFamily = 'Baloo2';
  static const bodyFamily = 'Manrope';

  /// Both fonts are bundled variable fonts: the weight is set on the `wght`
  /// axis as well as `fontWeight`, or the renderer draws the default instance.
  static List<FontVariation> _wght(FontWeight w) => [FontVariation('wght', w.value.toDouble())];

  static TextStyle display({
    double size = 24,
    FontWeight weight = FontWeight.w800,
    Color color = AppColors.ink900,
    double? height,
  }) =>
      TextStyle(
        fontFamily: displayFamily,
        fontSize: size,
        fontWeight: weight,
        fontVariations: _wght(weight),
        color: color,
        height: height ?? 1.15,
        letterSpacing: -0.01 * size,
      );

  static TextStyle body({
    double size = 14,
    FontWeight weight = FontWeight.w500,
    Color color = AppColors.ink800,
    double? height,
  }) =>
      TextStyle(
        fontFamily: bodyFamily,
        fontSize: size,
        fontWeight: weight,
        fontVariations: _wght(weight),
        color: color,
        height: height ?? 1.4,
      );

  // Tailwind's text scale, in logical pixels.
  static const double xs2 = 10.4; // text-[0.65rem]
  static const double xs = 12;
  static const double sm = 14;
  static const double base = 16;
  static const double lg = 18;
  static const double xl = 20;
  static const double xl2 = 24;
  static const double xl3 = 30;
  static const double xl4 = 36;
}

/// Tailwind spacing helper: `sp(4)` == 1rem == 16px.
double sp(double units) => units * 4;

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.brand600,
      primary: AppColors.brand600,
      secondary: AppColors.pink500,
      surface: AppColors.white,
      error: AppColors.wrong600,
    ),
    scaffoldBackgroundColor: AppColors.page,
    splashFactory: InkSparkle.splashFactory,
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: AppText.bodyFamily,
      bodyColor: AppColors.ink800,
      displayColor: AppColors.ink900,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.page,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      foregroundColor: AppColors.ink900,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.brand600,
      selectionColor: AppColors.brand200,
      selectionHandleColor: AppColors.brand600,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.white,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: AppColors.white,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.ink900,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      contentTextStyle: AppText.body(color: AppColors.white, weight: FontWeight.w600),
    ),
  );
}
