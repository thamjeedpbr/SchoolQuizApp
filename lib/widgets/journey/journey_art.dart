// The journey map's art library - the port of JourneySprites.vue plus the
// one-off drawings from JourneyScenery.vue and JourneyMap.vue (sun, clouds,
// birds, balloon, windmill, castle).
//
// Each object is the Vue SVG markup verbatim, one standalone document per
// `<symbol>`, with every `var(--color-*)` replaced by the matching AppColors
// token at build time. So the rule from docs/design-system.md still holds: no
// raw hex in here, re-tuning a token re-tunes the landscape.
//
// The two lighting rules the web art follows are kept as they are:
//   1. one light, from the top right - a white wash on the upper-right face, a
//      brand-900 one on the lower-left;
//   2. everything casts a shadow on the ground.

import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';

/// `#rrggbb` for a token, for use inside SVG markup.
String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

final _b900 = hex(AppColors.brand900);
final _b800 = hex(AppColors.brand800);
final _b700 = hex(AppColors.brand700);
final _b300 = hex(AppColors.brand300);
final _b200 = hex(AppColors.brand200);
final _b100 = hex(AppColors.brand100);
final _teal = hex(AppColors.teal500);
final _pink300 = hex(AppColors.pink300);
final _pink400 = hex(AppColors.pink400);
final _pink500 = hex(AppColors.pink500);
final _a300 = hex(AppColors.accent300);
final _a400 = hex(AppColors.accent400);
final _info500 = hex(AppColors.info500);
final _info600 = hex(AppColors.info600);

String _svg(String viewBox, String body) =>
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="$viewBox">$body</svg>';

abstract final class JourneyArt {
  /// A pine: three tiers, each split down the middle.
  static final pine = _svg('0 0 40 62', '''
<ellipse cx="20" cy="56" rx="14" ry="4.5" fill="$_b900" opacity="0.2"/>
<rect x="17.6" y="42" width="4.8" height="13" rx="1.6" fill="$_b900" opacity="0.55"/>
<g fill="$_teal"><path d="M20 2 33 25H7Z"/><path d="M20 16 35 40H5Z"/><path d="M20 29 37 52H3Z"/></g>
<g fill="$_b900" opacity="0.2"><path d="M20 2 33 25H7Z"/><path d="M20 16 35 40H5Z"/><path d="M20 29 37 52H3Z"/></g>
<g fill="$_b900" opacity="0.26"><path d="M20 2 20 25H7Z"/><path d="M20 16 20 40H5Z"/><path d="M20 29 20 52H3Z"/></g>
<g fill="#ffffff" opacity="0.2"><path d="M20 2 33 25H20Z"/><path d="M20 16 35 40H20Z"/><path d="M20 29 37 52H20Z"/></g>
''');

  /// A broadleaf: a cluster of discs shaded as one crown, by a clip.
  static final tree = _svg('0 0 46 58', '''
<defs><clipPath id="c"><circle cx="23" cy="18" r="13"/><circle cx="11" cy="26" r="9.5"/><circle cx="35" cy="26" r="9.5"/></clipPath></defs>
<ellipse cx="23" cy="52" rx="15" ry="4.5" fill="$_b900" opacity="0.22"/>
<rect x="20.4" y="30" width="5.2" height="20" rx="2" fill="$_b900" opacity="0.6"/>
<g clip-path="url(#c)">
<rect x="0" y="0" width="46" height="46" fill="$_teal"/>
<rect x="0" y="0" width="46" height="46" fill="$_b900" opacity="0.2"/>
<ellipse cx="6" cy="34" rx="24" ry="20" fill="$_b900" opacity="0.3"/>
<ellipse cx="32" cy="9" rx="18" ry="15" fill="#ffffff" opacity="0.3"/>
</g>
''');

  static final bush = _svg('0 0 34 22', '''
<defs><clipPath id="c"><circle cx="11" cy="12" r="7.5"/><circle cx="22" cy="11" r="8.5"/></clipPath></defs>
<ellipse cx="17" cy="19" rx="12" ry="3" fill="$_b900" opacity="0.2"/>
<g clip-path="url(#c)">
<rect x="0" y="0" width="34" height="22" fill="$_teal"/>
<rect x="0" y="0" width="34" height="22" fill="$_b900" opacity="0.2"/>
<ellipse cx="4" cy="20" rx="14" ry="10" fill="$_b900" opacity="0.3"/>
<ellipse cx="24" cy="5" rx="10" ry="8" fill="#ffffff" opacity="0.3"/>
</g>
''');

  static final rock = _svg('0 0 30 20', '''
<ellipse cx="15" cy="17.5" rx="12" ry="2.5" fill="$_b900" opacity="0.2"/>
<path d="M4 17 9 6l8-3 9 6 1 8Z" fill="$_b200"/>
<path d="M9 6l8-3 9 6-10 2Z" fill="#ffffff" opacity="0.55"/>
<path d="M4 17 9 6l7 5-1 6Z" fill="$_b900" opacity="0.22"/>
''');

  static final flower = _svg('0 0 20 26', '''
<path d="M10 25V12" stroke="$_b900" stroke-opacity="0.35" stroke-width="1.8" stroke-linecap="round"/>
<path d="M10 19c-3 0-4-2-5-3 2-1 4 0 5 3Z" fill="$_b900" opacity="0.3"/>
<g fill="$_pink300"><circle cx="10" cy="5" r="3.4"/><circle cx="5" cy="8.5" r="3.4"/><circle cx="15" cy="8.5" r="3.4"/><circle cx="7" cy="13" r="3.4"/><circle cx="13" cy="13" r="3.4"/></g>
<circle cx="10" cy="9" r="2.6" fill="$_a400"/>
''');

  static final cottage = _svg('0 0 54 46', '''
<ellipse cx="27" cy="43" rx="22" ry="4" fill="$_b900" opacity="0.2"/>
<path d="M10 42V20h34v22Z" fill="$_b100"/>
<path d="M27 20h17v22H27Z" fill="$_b900" opacity="0.12"/>
<path d="M27 4 50 22H4Z" fill="$_pink500"/>
<path d="M27 4 50 22H27Z" fill="$_b900" opacity="0.22"/>
<rect x="14" y="26" width="9" height="8" rx="1.5" fill="$_a400"/>
<rect x="31" y="28" width="9" height="14" rx="1.5" fill="$_b700"/>
''');

  static final boat = _svg('0 0 40 40', '''
<path d="M8 30h24l-4 7H12Z" fill="$_b800"/>
<path d="M20 30h12l-4 7h-8Z" fill="$_b900" opacity="0.3"/>
<path d="M19 4v25h-11Z" fill="#ffffff"/>
<path d="M22 10v19h10Z" fill="#ffffff" opacity="0.85"/>
<path d="M19 4v25h-5Z" fill="$_b900" opacity="0.12"/>
''');

  static final butterfly = _svg('0 0 28 22', '''
<g fill="$_pink400"><ellipse cx="8" cy="8" rx="7" ry="6"/><ellipse cx="20" cy="8" rx="7" ry="6"/><ellipse cx="9" cy="16" rx="5" ry="4.5"/><ellipse cx="19" cy="16" rx="5" ry="4.5"/></g>
<g fill="$_b900" opacity="0.25"><ellipse cx="8" cy="8" rx="7" ry="6"/><ellipse cx="9" cy="16" rx="5" ry="4.5"/></g>
<rect x="13" y="4" width="2" height="15" rx="1" fill="$_b900" opacity="0.7"/>
''');

  /// The sun: a soft corona with a bright core.
  static final sun = _svg('0 0 100 100', '''
<defs><radialGradient id="s">
<stop offset="0%" stop-color="$_a300" stop-opacity="1"/>
<stop offset="55%" stop-color="$_a400" stop-opacity="0.75"/>
<stop offset="100%" stop-color="$_a400" stop-opacity="0"/>
</radialGradient></defs>
<circle cx="50" cy="50" r="50" fill="url(#s)"/>
<circle cx="50" cy="50" r="17" fill="$_a300"/>
<circle cx="50" cy="50" r="17" fill="#ffffff" opacity="0.5"/>
''');

  /// A cloud, lit along the top and tinted underneath.
  static final cloud = _svg('0 0 120 52', '''
<g fill="#ffffff"><ellipse cx="60" cy="28" rx="34" ry="18"/><ellipse cx="34" cy="34" rx="22" ry="13"/><ellipse cx="88" cy="34" rx="24" ry="14"/></g>
<path d="M12 44a22 13 0 0 0 22 4 34 18 0 0 0 26 2 24 14 0 0 0 26-2 22 13 0 0 0 22-4Z" fill="$_b300" opacity="0.55"/>
''');

  /// Two strokes each is all a bird at this size needs to be (white/85).
  static final bird = _svg('0 0 24 12', '''
<g fill="none" stroke="#ffffff" stroke-opacity="0.85" stroke-width="1.6" stroke-linecap="round">
<path d="M1 7c3 0 4-4 6-4s3 4 5 4"/><path d="M12 7c3 0 4-3 6-3s2.5 3 5 3"/></g>
''');

  static final balloon = _svg('0 0 36 54', '''
<path d="M18 2c8 0 14 6.5 14 15 0 7.5-8 14-14 21C12 31 4 24.5 4 17 4 8.5 10 2 18 2Z" fill="$_pink400"/>
<path d="M18 2c3.6 0 6 6.5 6 15s-2.4 14.5-6 21c-3.6-6.5-6-12.5-6-21s2.4-15 6-15Z" fill="$_a400"/>
<path d="M18 2c-8 0-14 6.5-14 15 0 7.5 8 14 14 21Z" fill="$_b900" opacity="0.16"/>
<path d="M15 38h6l-1 6h-4z" fill="$_b800"/>
<rect x="14" y="43" width="8" height="6" rx="1.5" fill="$_b800"/>
''');

  /// Three mountain ranges, palest and flattest at the back. Stretched.
  static final mountains = _svg('0 0 320 186', '''
<g fill="$_b700" opacity="0.3"><path d="M-20 186 40 78l58 108Z"/><path d="M84 186 150 60l70 126Z"/><path d="M210 186 268 84l72 102Z"/></g>
<path d="M-10 186 62 52l70 134Z" fill="$_b800" opacity="0.62"/>
<path d="M62 52l70 134H62Z" fill="#ffffff" opacity="0.1"/>
<path d="M62 52 84 93H40Z" fill="#ffffff" opacity="0.62"/>
<path d="M104 186 186 22l86 164Z" fill="$_b900" opacity="0.7"/>
<path d="M186 22l86 164h-86Z" fill="#ffffff" opacity="0.12"/>
<path d="M186 22 212 74l-14-6-12 8-12-10-8 6Z" fill="#ffffff" opacity="0.82"/>
''');

  /// A lake: a shoreline ring, water darkening away from the near bank, ripples.
  static final lake = _svg('0 0 120 70', '''
<defs><linearGradient id="w" x1="0" y1="0" x2="0" y2="1">
<stop offset="0%" stop-color="$_info600"/><stop offset="55%" stop-color="$_info500"/><stop offset="100%" stop-color="$_info500"/>
</linearGradient></defs>
<ellipse cx="60" cy="35" rx="59" ry="34" fill="#ffffff" opacity="0.35"/>
<ellipse cx="60" cy="35" rx="55" ry="30" fill="url(#w)"/>
<g stroke="#ffffff" stroke-opacity="0.6" stroke-width="2" stroke-linecap="round" fill="none">
<path d="M32 28h16"/><path d="M62 40h20"/><path d="M44 48h12"/></g>
''');

  /// The windmill without its sails (they turn on their own layer).
  static final windmill = _svg('0 0 44 66', '''
<ellipse cx="22" cy="62" rx="17" ry="4" fill="$_b900" opacity="0.2"/>
<path d="M15 24h14l4 36H11Z" fill="$_b100"/>
<path d="M22 24h7l4 36h-11Z" fill="$_b900" opacity="0.14"/>
<path d="M22 12 32 25H12Z" fill="$_pink500"/>
<path d="M22 12 32 25H22Z" fill="$_b900" opacity="0.22"/>
<rect x="19" y="48" width="6" height="12" rx="1" fill="$_b700"/>
''');

  /// The four sails, in the windmill's own viewBox, turning about (22, 22).
  static final windmillSails = _svg('0 0 44 66', '''
<g fill="#ffffff">
<rect x="20.6" y="4" width="2.8" height="17" rx="1.4"/><rect x="20.6" y="23" width="2.8" height="17" rx="1.4"/>
<rect x="3" y="20.6" width="17" height="2.8" rx="1.4"/><rect x="24" y="20.6" width="17" height="2.8" rx="1.4"/></g>
''');

  static final windmillHub = _svg('0 0 44 66', '<circle cx="22" cy="22" r="2.6" fill="$_a400"/>');

  /// The castle at the end of the road, lit from the top right like the rest.
  static final castle = _svg('0 0 88 74', '''
<ellipse cx="44" cy="70" rx="32" ry="5" fill="$_b900" opacity="0.25"/>
<path d="M10 68V26h18v42Z" fill="$_b100"/>
<path d="M60 68V26h18v42Z" fill="$_b100"/>
<path d="M28 68V14h32v54Z" fill="$_b100"/>
<path d="M10 68V26h6v42Z" fill="$_b900" opacity="0.16"/>
<path d="M60 68V26h6v42Z" fill="$_b900" opacity="0.16"/>
<path d="M28 68V14h8v54Z" fill="$_b900" opacity="0.16"/>
<g fill="$_b100">
<path d="M10 26h4v-6h-4Zm7 0h4v-6h-4Zm7 0h4v-6h-4Z"/>
<path d="M60 26h4v-6h-4Zm7 0h4v-6h-4Zm7 0h4v-6h-4Z"/>
<path d="M28 14h5V7h-5Zm9 0h5V7h-5Zm9 0h5V7h-5Zm9 0h5V7h-5Z"/></g>
<path d="M19 4 30 20H8Z" fill="$_pink500"/>
<path d="M19 4 30 20H19Z" fill="$_b900" opacity="0.22"/>
<path d="M69 4 80 20H58Z" fill="$_pink500"/>
<path d="M69 4 80 20H69Z" fill="$_b900" opacity="0.22"/>
<path d="M38 68V50a6 6 0 0 1 12 0v18Z" fill="$_b800"/>
<rect x="33" y="26" width="7" height="9" rx="2" fill="$_a400"/>
<rect x="48" y="26" width="7" height="9" rx="2" fill="$_a400"/>
<rect x="16" y="36" width="6" height="8" rx="2" fill="$_a400"/>
<rect x="66" y="36" width="6" height="8" rx="2" fill="$_a400"/>
<g stroke="$_b800" stroke-width="1.6" stroke-linecap="round"><path d="M19 4V0"/><path d="M69 4V0"/></g>
<path d="M19 1h7l-2 2.5 2 2.5h-7Z" fill="$_pink500"/>
<path d="M69 1h7l-2 2.5 2 2.5h-7Z" fill="$_pink500"/>
''');
}

// ---------------------------------------------------------------------------
// Motion helpers - the CSS keyframes, evaluated against one shared clock.
// ---------------------------------------------------------------------------

/// Progress 0..1 through a looping animation of [period] seconds at time [t].
/// [delay] is the CSS `animation-delay` (negative starts part-way through).
double loopAt(double t, double period, [double delay = 0]) => ((t - delay) % period) / period;

/// A keyframed value: [stops] are 0..1 offsets, [values] what to hold there,
/// and [curve] the timing function applied per segment, as CSS does.
double keyframes(double p, List<double> stops, List<double> values, [Curve curve = Curves.linear]) {
  if (p <= stops.first) return values.first;
  for (var i = 1; i < stops.length; i++) {
    if (p <= stops[i]) {
      final span = stops[i] - stops[i - 1];
      final local = span <= 0 ? 1.0 : (p - stops[i - 1]) / span;
      return values[i - 1] + (values[i] - values[i - 1]) * curve.transform(local.clamp(0.0, 1.0));
    }
  }
  return values.last;
}

/// `ease-in-out` back and forth: 0 at the ends, 1 at the middle.
double pingPong(double p) => keyframes(p, const [0, 0.5, 1], const [0, 1, 0], Curves.easeInOut);
