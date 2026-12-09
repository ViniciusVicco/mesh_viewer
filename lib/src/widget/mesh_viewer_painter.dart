import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:mesh_viewer/src/rendering/mesh_frame_parameters.dart';
import 'package:mesh_viewer/src/rendering/mesh_renderer.dart';
import 'package:mesh_viewer/src/scene/mesh_axis_gizmo_painter.dart';
import 'package:mesh_viewer/src/scene/mesh_rotation_pivot_marker_painter.dart';
import 'package:mesh_viewer/src/scene/mesh_scene_layer_painter.dart';

final class MeshViewerPainter extends CustomPainter {
  MeshViewerPainter({
    required this.meshRenderer,
    required this.buildFrameParameters,
    required this.rotationPivotMarkerVisibility,
    required super.repaint,
  });

  final MeshRenderer meshRenderer;
  final MeshFrameParameters Function(Size logicalSize) buildFrameParameters;
  final ValueListenable<bool> rotationPivotMarkerVisibility;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final frameParameters = buildFrameParameters(size);
    MeshSceneLayerPainter.paintBackgroundAndGround(canvas, frameParameters);
    meshRenderer.paintMeshFrame(
      canvas,
      frameParameters.withTransparentMeshBackground(),
    );
    final sceneAnchor = frameParameters.style.sceneAnchor;
    if (sceneAnchor.showAxisGizmo) {
      MeshAxisGizmoPainter.paintAxisGizmo(
        canvas,
        frameParameters.logicalViewportSize,
        frameParameters.cameraMatrices.viewMatrix,
        sceneAnchor.axisGizmoAlignment,
      );
    }
    if (sceneAnchor.showRotationPivotMarker &&
        rotationPivotMarkerVisibility.value) {
      MeshRotationPivotMarkerPainter.paintRotationPivotMarker(
        canvas,
        frameParameters,
      );
    }
  }

  @override
  bool shouldRepaint(MeshViewerPainter oldDelegate) {
    return oldDelegate.meshRenderer != meshRenderer ||
        oldDelegate.buildFrameParameters != buildFrameParameters ||
        oldDelegate.rotationPivotMarkerVisibility !=
            rotationPivotMarkerVisibility;
  }
}
