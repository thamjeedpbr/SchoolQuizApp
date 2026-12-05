import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';
import '../dashboard/common.dart';

/// The confetti behind the greeting - a cloud, stars, scattered dots and a
/// paper plane trailing a dashed line (`AppHeaderDecor.vue`).
///
/// Purely decorative: no semantics and no hit testing, so none of it can take a
/// tap meant for the bell or the child switcher. Drawn with `BoxFit.cover`, the
/// SVG's `preserveAspectRatio="xMidYMid slice"`.
class AppHeaderDecor extends StatelessWidget {
  const AppHeaderDecor({super.key});

  static final String _svg = () {
    final b100 = svgHex(AppColors.brand100);
    final b200 = svgHex(AppColors.brand200);
    final b300 = svgHex(AppColors.brand300);
    final b500 = svgHex(AppColors.brand500);
    final b700 = svgHex(AppColors.brand700);
    final p200 = svgHex(AppColors.pink200);
    final a300 = svgHex(AppColors.accent300);
    final a400 = svgHex(AppColors.accent400);

    return '''
<svg viewBox="0 0 400 340" xmlns="http://www.w3.org/2000/svg">
  <g fill="$b100" opacity="0.8">
    <ellipse cx="150" cy="136" rx="30" ry="17"/>
    <ellipse cx="126" cy="143" rx="20" ry="12"/>
    <ellipse cx="174" cy="144" rx="22" ry="13"/>
    <rect x="120" y="138" width="60" height="13" rx="6.5"/>
  </g>
  <path d="M150 196c22 4 38-2 48-20" fill="none" stroke="$b300" stroke-width="2" stroke-linecap="round" stroke-dasharray="1 7" opacity="0.9"/>
  <g transform="rotate(-20 212 168)">
    <path d="M200 162l26-10-10 26-5-9.5-11-6.5Z" fill="$b500"/>
    <path d="M211 178l5-9.5 10-16.5-15 26Z" fill="$b700"/>
  </g>
  <g fill="$a400">
    <path d="M262 92l2.6 5.6 6.1.8-4.5 4.2 1.1 6-5.3-2.9-5.3 2.9 1.1-6-4.5-4.2 6.1-.8L262 92Z" opacity="0.9"/>
    <path d="M104 296l1.9 4 4.3.6-3.1 3 .7 4.3-3.8-2-3.8 2 .7-4.3-3.1-3 4.3-.6 1.9-4Z" opacity="0.75"/>
  </g>
  <circle cx="26" cy="286" r="3.5" fill="$b200"/>
  <circle cx="52" cy="312" r="2.5" fill="$p200"/>
  <circle cx="16" cy="318" r="2" fill="$a300"/>
  <circle cx="138" cy="318" r="3" fill="$b200"/>
  <circle cx="76" cy="272" r="2.2" fill="$p200"/>
  <circle cx="172" cy="292" r="2.4" fill="$b200"/>
  <circle cx="238" cy="118" r="2.6" fill="$b200"/>
  <circle cx="96" cy="176" r="2.2" fill="$p200"/>
  <g fill="$b300" opacity="0.8">
    <rect x="86" y="146" width="6" height="6" rx="1.5" transform="rotate(45 89 149)"/>
    <rect x="196" y="308" width="5" height="5" rx="1.2" transform="rotate(45 198 310)"/>
  </g>
</svg>''';
  }();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: SvgPicture.string(_svg, fit: BoxFit.cover, width: double.infinity, height: double.infinity),
      ),
    );
  }
}
