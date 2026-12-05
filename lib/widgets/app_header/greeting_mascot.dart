import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';
import '../dashboard/common.dart';

/// The waving character beside the greeting, chosen by the child's gender
/// (`AppGreetingMascot.vue`).
///
/// The rendered characters are `assets/images/mascot-boy.png` and
/// `mascot-girl.png`. A child who gave no gender gets the boy artwork - the
/// house character - rather than the hand-drawn fallback, which only appears
/// if the image fails to load.
class AppGreetingMascot extends StatelessWidget {
  const AppGreetingMascot({super.key, this.gender, this.width = 96});

  final String? gender;
  final double width;

  String get _variant => switch (gender) {
        'male' => 'boy',
        'female' => 'girl',
        _ => 'neutral',
      };

  @override
  Widget build(BuildContext context) {
    final variant = _variant;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: SizedBox(
          width: width,
          child: Image.asset(
            'assets/images/mascot-${variant == 'girl' ? 'girl' : 'boy'}.png',
            width: width,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => SvgPicture.string(_fallback(variant), width: width),
          ),
        ),
      ),
    );
  }
}

// The drawn fallback's own illustration palette, as in the Vue component: skin
// and hair have no place in the brand tokens, so they are named here once.
const _skinBase = Color(0xFFF8D3B4);
const _skinShade = Color(0xFFEEBD99);
const _hair = Color(0xFF3A2318);
const _hairDark = Color(0xFF2A1810);
const _mouth = Color(0xFF7A3B3B);

String _fallback(String variant) {
  final girl = variant == 'girl';
  final top = svgHex(girl ? AppColors.pink400 : AppColors.accent400);
  final topShade = svgHex(girl ? AppColors.pink600 : AppColors.accent500);
  final skin = svgHex(_skinBase);
  final shade = svgHex(_skinShade);
  final hair = svgHex(_hair);
  final hairDark = svgHex(_hairDark);
  final strap = svgHex(AppColors.brand600);
  final book = svgHex(AppColors.brand500);
  final spine = svgHex(AppColors.brand700);
  final white = svgHex(AppColors.white);
  final pink = svgHex(AppColors.pink300);
  final mouth = svgHex(_mouth);

  return '''
<svg viewBox="0 0 200 216" xmlns="http://www.w3.org/2000/svg">
  <path d="M70 150 34 76" stroke="$top" stroke-width="26" stroke-linecap="round" fill="none"/>
  <g fill="$skin">
    <circle cx="29" cy="60" r="17"/>
    <rect x="15" y="26" width="10" height="26" rx="5" transform="rotate(-14 20 39)"/>
    <rect x="26" y="21" width="10" height="30" rx="5" transform="rotate(-5 31 36)"/>
    <rect x="37" y="24" width="10" height="28" rx="5" transform="rotate(5 42 38)"/>
    <rect x="47" y="32" width="10" height="24" rx="5" transform="rotate(15 52 44)"/>
    <rect x="6" y="52" width="10" height="20" rx="5" transform="rotate(-42 11 62)"/>
  </g>
  <path fill="$top" d="M100 122c26 0 44 15 44 38v56H56v-56c0-23 18-38 44-38Z"/>
  <path fill="$topShade" d="M100 118c19 0 34 7 40 18-13-6-25-9-40-9s-27 3-40 9c6-11 21-18 40-18Z"/>
  <path d="M78 130 72 216" stroke="$strap" stroke-width="11" stroke-linecap="round" fill="none"/>
  <path d="M122 130l6 86" stroke="$strap" stroke-width="11" stroke-linecap="round" fill="none"/>
  <g transform="rotate(-6 116 186)">
    <rect x="96" y="158" width="48" height="58" rx="5" fill="$book"/>
    <rect x="96" y="158" width="9" height="58" rx="4" fill="$spine"/>
    <rect x="112" y="170" width="22" height="5" rx="2.5" fill="$white" opacity="0.55"/>
  </g>
  <path d="M140 150c6 20 2 36-14 44" stroke="$top" stroke-width="24" stroke-linecap="round" fill="none"/>
  <circle cx="122" cy="196" r="14" fill="$skin"/>
  <circle cx="54" cy="86" r="10" fill="$shade"/>
  <circle cx="146" cy="86" r="10" fill="$shade"/>
  <circle cx="100" cy="78" r="48" fill="$skin"/>
  <path fill="$hair" d="M100 28c-27 0-48 18-48 42 0 6 1 11 3 15 1-13 6-22 14-27-1 6 0 11 3 15 2-13 10-21 23-24 12-3 24 0 33 8 6 6 9 14 9 24 0 2 0 3-1 5 7-4 11-11 11-20 0-22-20-38-47-38Z"/>
  <path fill="$hairDark" d="M124 34c9 4 16 11 19 20-6-8-14-14-25-17-11-3-22-2-31 3 10-7 24-9 37-6Z"/>
  <rect x="66" y="62" width="24" height="7" rx="3.5" fill="$hairDark" transform="rotate(-7 78 65)"/>
  <rect x="110" y="62" width="24" height="7" rx="3.5" fill="$hairDark" transform="rotate(7 122 65)"/>
  <ellipse cx="80" cy="84" rx="12" ry="13.5" fill="$white"/>
  <ellipse cx="120" cy="84" rx="12" ry="13.5" fill="$white"/>
  <circle cx="81" cy="85" r="8.5" fill="$hair"/>
  <circle cx="119" cy="85" r="8.5" fill="$hair"/>
  <circle cx="84" cy="81" r="3.2" fill="$white"/>
  <circle cx="122" cy="81" r="3.2" fill="$white"/>
  <ellipse cx="100" cy="97" rx="6" ry="5" fill="$shade"/>
  <path d="M85 106c4 11 26 11 30 0 0 0-15 4-30 0Z" fill="$mouth"/>
  <path d="M92 113c3 4 13 4 16 0-2-3-14-3-16 0Z" fill="$pink"/>
  <circle cx="68" cy="99" r="7" fill="$pink" opacity="0.45"/>
  <circle cx="132" cy="99" r="7" fill="$pink" opacity="0.45"/>
  ${girl ? '<circle cx="48" cy="106" r="14" fill="$hair"/><circle cx="152" cy="106" r="14" fill="$hair"/>' : ''}
</svg>''';
}
