import 'dart:ui';

import 'package:flutter/painting.dart'
    show
        Alignment,
        FontWeight,
        TextAlign,
        TextDirection,
        TextPainter,
        TextSpan,
        TextStyle;
import 'package:vector_math/vector_math_64.dart' show Matrix4;

/// Paints the X, Y and Z axes of the mesh file as a gizmo in a viewport corner.
final class MeshAxisGizmoPainter {
  const MeshAxisGizmoPainter._();

  static const Color axisXColor = Color(0xFFE53935);
  static const Color axisYColor = Color(0xFF43A047);
  static const Color axisZColor = Color(0xFF1E88E5);

  static const double _gizmoEdgeLength = 88;
  static const double _viewportMargin = 8;
  static const double _axisLabelReserve = 16;
  static const double _axisStrokeWidth = 2.5;
  static const double _axisLabelFontSize = 12;
  static const double _axisLabelOutwardOffset = 8;

  static const List<_GizmoAxis> _gizmoAxes = [
    _GizmoAxis(label: 'X', color: axisXColor, modelAxisColumnIndex: 0),
    _GizmoAxis(label: 'Y', color: axisYColor, modelAxisColumnIndex: 1),
    _GizmoAxis(label: 'Z', color: axisZColor, modelAxisColumnIndex: 2),
  ];

  // Laid out once and indexed by modelAxisColumnIndex.
  static final List<TextPainter> _axisLabelPainters = [
    for (final gizmoAxis in _gizmoAxes)
      TextPainter(
        text: TextSpan(
          text: gizmoAxis.label,
          style: TextStyle(
            color: gizmoAxis.color,
            fontSize: _axisLabelFontSize,
            fontWeight: FontWeight.bold,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(),
  ];

  /// Paints the gizmo in the corner of [logicalViewportSize] chosen by
  /// [alignment].
  ///
  /// [modelToViewMatrix] is the model to view transform. Only its rotation is
  /// used, so the axes are the file axes as the camera sees them. Axes farther
  /// from the camera are painted first.
  static void paintAxisGizmo(
    Canvas canvas,
    Size logicalViewportSize,
    Matrix4 modelToViewMatrix,
    Alignment alignment,
  ) {
    final availableArea = (Offset.zero & logicalViewportSize).deflate(
      _viewportMargin,
    );
    if (availableArea.width < _gizmoEdgeLength ||
        availableArea.height < _gizmoEdgeLength) {
      return;
    }
    final gizmoCenter = alignment
        .inscribe(const Size.square(_gizmoEdgeLength), availableArea)
        .center;
    final axisLength = _gizmoEdgeLength / 2 - _axisLabelReserve;
    final orderedAxes = [
      for (final gizmoAxis in _gizmoAxes)
        (
          axis: gizmoAxis,
          viewX: modelToViewMatrix.entry(0, gizmoAxis.modelAxisColumnIndex),
          viewY: modelToViewMatrix.entry(1, gizmoAxis.modelAxisColumnIndex),
          viewZ: modelToViewMatrix.entry(2, gizmoAxis.modelAxisColumnIndex),
        ),
    ]..sort((first, second) => first.viewZ.compareTo(second.viewZ));
    for (final orderedAxis in orderedAxes) {
      if (!orderedAxis.viewX.isFinite || !orderedAxis.viewY.isFinite) continue;
      final screenDirection = Offset(orderedAxis.viewX, -orderedAxis.viewY);
      _paintAxis(
        canvas,
        gizmoCenter,
        screenDirection,
        axisLength,
        orderedAxis.axis,
      );
    }
  }

  static void _paintAxis(
    Canvas canvas,
    Offset gizmoCenter,
    Offset screenDirection,
    double axisLength,
    _GizmoAxis gizmoAxis,
  ) {
    final axisTip = gizmoCenter + screenDirection * axisLength;
    canvas.drawLine(
      gizmoCenter,
      axisTip,
      Paint()
        ..color = gizmoAxis.color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = _axisStrokeWidth,
    );
    final labelPainter = _axisLabelPainters[gizmoAxis.modelAxisColumnIndex];
    final labelCenter =
        axisTip +
        (screenDirection.distance > 0
                ? screenDirection / screenDirection.distance
                : Offset.zero) *
            _axisLabelOutwardOffset;
    labelPainter.paint(
      canvas,
      labelCenter - Offset(labelPainter.width / 2, labelPainter.height / 2),
    );
  }
}

final class _GizmoAxis {
  const _GizmoAxis({
    required this.label,
    required this.color,
    required this.modelAxisColumnIndex,
  });

  final String label;
  final Color color;
  final int modelAxisColumnIndex;
}
