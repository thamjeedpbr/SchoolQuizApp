// Small layout helpers shared by the dashboard and quiz-picker widgets.

import 'dart:math' as math;

import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// `#rrggbb` for a token colour, for SVG strings drawn with flutter_svg.
String svgHex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// The horizontal padding `AppPage` puts around its column, so a child can
/// bleed back out to the screen edges (the web's `-mx-4 sm:-mx-6`).
double pageSidePad(BuildContext context, {double maxWidth = 720}) {
  final width = MediaQuery.sizeOf(context).width;
  final hPad = width >= 640 ? 24.0 : 16.0;
  return math.max(hPad, (width - maxWidth) / 2);
}

/// Lets [child] run edge to edge inside an `AppPage` column.
class FullBleed extends StatelessWidget {
  const FullBleed({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final pad = pageSidePad(context);
    return LayoutBuilder(
      builder: (context, c) => OverflowBox(
        minWidth: c.maxWidth + pad * 2,
        maxWidth: c.maxWidth + pad * 2,
        fit: OverflowBoxFit.deferToChild,
        child: child,
      ),
    );
  }
}

/// A stroked inline SVG path with its own viewBox - the Vue code's
/// `<svg viewBox="0 0 20 20"><path d=... stroke="currentColor"/></svg>`.
class StrokeIcon extends StatelessWidget {
  const StrokeIcon(
    this.d, {
    super.key,
    this.viewBox = 20,
    this.size = 16,
    required this.color,
    this.strokeWidth = 2.4,
  });

  final String d;
  final double viewBox;
  final double size;
  final Color color;
  final double strokeWidth;

  /// `m7 4 6 6-6 6` - the chevron every card in the app ends with.
  static const chevron = 'm7 4 6 6-6 6';

  /// `M4 10h11m-4-5 5 5-5 5` - the "View All" arrow.
  static const arrow = 'M4 10h11m-4-5 5 5-5 5';

  @override
  Widget build(BuildContext context) {
    final svg = '<svg viewBox="0 0 $viewBox $viewBox" fill="none" xmlns="http://www.w3.org/2000/svg">'
        '<path d="$d" stroke="${svgHex(color)}" stroke-width="$strokeWidth" '
        'stroke-linecap="round" stroke-linejoin="round"/></svg>';
    return ExcludeSemantics(child: SvgPicture.string(svg, width: size, height: size));
  }
}

/// A row of equal-width, equal-height cells - a CSS `grid grid-cols-N` row,
/// where every tile stretches to the tallest one so their buttons line up.
class EqualRow extends StatelessWidget {
  const EqualRow({super.key, required this.children, this.gap = 8, this.divider});

  final List<Widget> children;
  final double gap;

  /// Drawn between cells instead of a gap (`divide-x`).
  final Widget? divider;

  @override
  Widget build(BuildContext context) {
    final cells = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) cells.add(divider ?? SizedBox(width: gap));
      cells.add(Expanded(child: children[i]));
    }
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells),
    );
  }
}

/// [children] laid out N to a row, each row an [EqualRow].
class EqualGrid extends StatelessWidget {
  const EqualGrid({super.key, required this.columns, required this.children, this.gap = 8, this.runGap});

  final int columns;
  final List<Widget> children;
  final double gap;
  final double? runGap;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final slice = children.sublist(i, math.min(i + columns, children.length));
      while (slice.length < columns) {
        slice.add(const SizedBox.shrink());
      }
      if (rows.isNotEmpty) rows.add(SizedBox(height: runGap ?? gap));
      rows.add(EqualRow(gap: gap, children: slice));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}
