import 'dart:ui';

import 'package:mesh_viewer/src/rendering/mesh_frame_parameters.dart';
import 'package:mesh_viewer/src/scene/mesh_scene_point_projector.dart';

/// Paints a marker at the point the camera orbits around.
final class MeshRotationPivotMarkerPainter {
  const MeshRotationPivotMarkerPainter._();

  static const double _markerRadius = 7;
  static const double _crosshairHalfLength = 12;
  static const double _outlineStrokeWidth = 4;
  static const double _markerStrokeWidth = 2;
  static const Color _outlineColor = Color(0x99000000);
  static const Color _markerColor = Color(0xFFFFFFFF);

  /// Paints the marker at the projected camera target.
  ///
  /// Paints nothing when the target is not in front of the camera.
  static void paintRotationPivotMarker(
    Canvas canvas,
    MeshFrameParameters frameParameters,
  ) {
    final logicalViewportSize = frameParameters.logicalViewportSize;
    final projectedTarget = MeshScenePointProjector(
      cameraMatrices: frameParameters.cameraMatrices,
      logicalViewportWidth: logicalViewportSize.width,
      logicalViewportHeight: logicalViewportSize.height,
    ).projectScenePointToLogicalScreen(frameParameters.cameraTargetInScene);
    if (projectedTarget == null) return;
    final markerCenter = Offset(projectedTarget.x, projectedTarget.y);
    final markerPath = Path()
      ..addOval(Rect.fromCircle(center: markerCenter, radius: _markerRadius))
      ..moveTo(markerCenter.dx - _crosshairHalfLength, markerCenter.dy)
      ..lineTo(markerCenter.dx + _crosshairHalfLength, markerCenter.dy)
      ..moveTo(markerCenter.dx, markerCenter.dy - _crosshairHalfLength)
      ..lineTo(markerCenter.dx, markerCenter.dy + _crosshairHalfLength);
    canvas.drawPath(
      markerPath,
      _strokePaint(_outlineColor, _outlineStrokeWidth),
    );
    canvas.drawPath(markerPath, _strokePaint(_markerColor, _markerStrokeWidth));
  }

  static Paint _strokePaint(Color color, double strokeWidth) {
    return Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth;
  }
}
