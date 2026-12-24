import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// A header that stays at the top of the scroll view while [body] scrolls under
/// it, and leaves with the end of [body] - CSS `position: sticky; top: 0`.
///
/// For content inside an ordinary scroll view, where a sliver is no use. A
/// header taller than half the view is left where it is: stuck, it would hide
/// what it is there to help with.
class StickyHeader extends MultiChildRenderObjectWidget {
  StickyHeader({super.key, required Widget header, required Widget body}) : super(children: [header, body]);

  @override
  RenderStickyHeader createRenderObject(BuildContext context) => RenderStickyHeader(Scrollable.maybeOf(context)?.position);

  @override
  void updateRenderObject(BuildContext context, RenderStickyHeader renderObject) =>
      renderObject.position = Scrollable.maybeOf(context)?.position;
}

class _StickyParentData extends ContainerBoxParentData<RenderBox> {}

class RenderStickyHeader extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _StickyParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _StickyParentData> {
  RenderStickyHeader(this._position);

  ScrollPosition? _position;
  set position(ScrollPosition? value) {
    if (value == _position) return;
    if (attached) _position?.removeListener(markNeedsPaint);
    _position = value;
    if (attached) _position?.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  RenderBox get _header => firstChild!;
  RenderBox get _body => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _StickyParentData) child.parentData = _StickyParentData();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _position?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _position?.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void performLayout() {
    final inner = constraints.widthConstraints();
    _header.layout(inner, parentUsesSize: true);
    _body.layout(inner, parentUsesSize: true);
    (_body.parentData! as _StickyParentData).offset = Offset(0, _header.size.height);
    size = constraints.constrain(
      Size(math.max(_header.size.width, _body.size.width), _header.size.height + _body.size.height),
    );
  }

  /// How far down the header sits, now.
  double get _shift {
    final position = _position;
    final viewport = RenderAbstractViewport.maybeOf(this);
    if (position == null || viewport == null || !position.hasPixels || !position.hasViewportDimension) return 0;
    if (_header.size.height > position.viewportDimension / 2) return 0;
    final top = viewport.getOffsetToReveal(this, 0).offset;
    return (position.pixels - top).clamp(0.0, _body.size.height);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    context.paintChild(_body, offset + Offset(0, _header.size.height));
    context.paintChild(_header, offset + Offset(0, _shift));
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(0, child == _header ? _shift : _header.size.height, 0, 1);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final (child, dy) in [(_header, _shift), (_body, _header.size.height)]) {
      final hit = result.addWithPaintOffset(
        offset: Offset(0, dy),
        position: position,
        hitTest: (result, local) => child.hitTest(result, position: local),
      );
      if (hit) return true;
    }
    return false;
  }
}
