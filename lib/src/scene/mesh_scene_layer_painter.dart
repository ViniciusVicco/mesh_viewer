import 'dart:math';
import 'dart:ui';

import 'package:mesh_viewer/src/rendering/mesh_frame_parameters.dart';
import 'package:mesh_viewer/src/scene/mesh_ground_grid_geometry.dart';
import 'package:mesh_viewer/src/scene/mesh_scene_point_projector.dart';
import 'package:vector_math/vector_math_64.dart' show Matrix4, Vector3;

/// Paints the layers under the mesh: background, ground shadow and ground grid.
final class MeshSceneLayerPainter {
  const MeshSceneLayerPainter._();

  static const int _shadowOutlinePointCount = 48;
  static const double _shadowRadiusScale = 1.1;
  static const double _gridStrokeWidth = 1;
  static const double _minimumEllipseArea = 1e-6;

  /// Paints the background color, then the shadow, then the grid.
  static void paintBackgroundAndGround(
    Canvas canvas,
    MeshFrameParameters frameParameters,
  ) {
    final style = frameParameters.style;
    final logicalViewportSize = frameParameters.logicalViewportSize;
    if (style.backgroundColor.a > 0) {
      canvas.drawRect(
        Offset.zero & logicalViewportSize,
        Paint()..color = style.backgroundColor,
      );
    }
    final sceneAnchor = style.sceneAnchor;
    if (!sceneAnchor.showsGround) return;
    final projector = MeshScenePointProjector(
      cameraMatrices: frameParameters.cameraMatrices,
      logicalViewportWidth: logicalViewportSize.width,
      logicalViewportHeight: logicalViewportSize.height,
    );
    if (sceneAnchor.showGroundShadow) {
      _paintGroundShadow(
        canvas,
        frameParameters,
        projector,
        sceneAnchor.groundShadowColor,
      );
    }
    if (sceneAnchor.showGroundGrid) {
      _paintGroundGrid(
        canvas,
        frameParameters,
        projector,
        sceneAnchor.groundGridColor,
      );
    }
  }

  static void _paintGroundShadow(
    Canvas canvas,
    MeshFrameParameters frameParameters,
    MeshScenePointProjector projector,
    Color shadowColor,
  ) {
    final sceneBoundingBox = frameParameters.sceneFrame.sceneBoundingBox;
    final groundHeight = frameParameters.sceneFrame.groundHeightInScene;
    final centerX = sceneBoundingBox.centerX;
    final centerZ = sceneBoundingBox.centerZ;
    final radiusX =
        _shadowRadiusScale *
        (sceneBoundingBox.maximumX - sceneBoundingBox.minimumX) /
        2;
    final radiusZ =
        _shadowRadiusScale *
        (sceneBoundingBox.maximumZ - sceneBoundingBox.minimumZ) /
        2;
    final projectedCenter = projector.projectScenePointToLogicalScreen(
      Vector3(centerX, groundHeight, centerZ),
    );
    if (projectedCenter == null) return;
    final projectedMajorAxisEnd = projector.projectScenePointToLogicalScreen(
      Vector3(centerX + radiusX, groundHeight, centerZ),
    );
    final projectedMinorAxisEnd = projector.projectScenePointToLogicalScreen(
      Vector3(centerX, groundHeight, centerZ + radiusZ),
    );
    if (projectedMajorAxisEnd == null || projectedMinorAxisEnd == null) return;
    final unitCircleToProjectedEllipse = Matrix4.identity()
      ..setEntry(0, 0, projectedMajorAxisEnd.x - projectedCenter.x)
      ..setEntry(1, 0, projectedMajorAxisEnd.y - projectedCenter.y)
      ..setEntry(0, 1, projectedMinorAxisEnd.x - projectedCenter.x)
      ..setEntry(1, 1, projectedMinorAxisEnd.y - projectedCenter.y)
      ..setEntry(0, 3, projectedCenter.x)
      ..setEntry(1, 3, projectedCenter.y);
    final ellipseArea = unitCircleToProjectedEllipse.determinant();
    if (!ellipseArea.isFinite || ellipseArea.abs() < _minimumEllipseArea) {
      return;
    }
    final outline = Path();
    for (
      var pointIndex = 0;
      pointIndex < _shadowOutlinePointCount;
      pointIndex++
    ) {
      final angle = 2 * pi * pointIndex / _shadowOutlinePointCount;
      final projectedPoint = projector.projectScenePointToLogicalScreen(
        Vector3(
          centerX + radiusX * cos(angle),
          groundHeight,
          centerZ + radiusZ * sin(angle),
        ),
      );
      if (projectedPoint == null) return;
      if (pointIndex == 0) {
        outline.moveTo(projectedPoint.x, projectedPoint.y);
      } else {
        outline.lineTo(projectedPoint.x, projectedPoint.y);
      }
    }
    outline.close();
    canvas.drawPath(
      outline,
      Paint()
        ..shader = Gradient.radial(
          Offset.zero,
          1,
          [shadowColor, shadowColor.withAlpha(0)],
          null,
          TileMode.clamp,
          unitCircleToProjectedEllipse.storage,
        ),
    );
  }

  static void _paintGroundGrid(
    Canvas canvas,
    MeshFrameParameters frameParameters,
    MeshScenePointProjector projector,
    Color gridColor,
  ) {
    final gridGeometry = MeshGroundGridGeometry.forSceneBoundingBox(
      frameParameters.sceneFrame.sceneBoundingBox,
    );
    final gridPath = Path();
    for (final (segmentStart, segmentEnd)
        in gridGeometry.buildLineSegmentsInScene()) {
      final clippedSegment = projector.clipSceneSegmentToNearPlane(
        segmentStart,
        segmentEnd,
      );
      if (clippedSegment == null) continue;
      final projectedStart = projector.projectScenePointToLogicalScreen(
        clippedSegment.$1,
      );
      final projectedEnd = projector.projectScenePointToLogicalScreen(
        clippedSegment.$2,
      );
      if (projectedStart == null || projectedEnd == null) continue;
      gridPath
        ..moveTo(projectedStart.x, projectedStart.y)
        ..lineTo(projectedEnd.x, projectedEnd.y);
    }
    canvas.drawPath(
      gridPath,
      Paint()
        ..color = gridColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = _gridStrokeWidth,
    );
  }
}
