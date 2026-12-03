import 'package:flutter/rendering.dart';
import 'package:mesh_viewer/src/rendering/mesh_frame_parameters.dart';
import 'package:mesh_viewer/src/rendering/mesh_renderer.dart';

final class MeshViewerPainter extends CustomPainter {
  MeshViewerPainter({
    required this.meshRenderer,
    required this.buildFrameParameters,
    required super.repaint,
  });

  final MeshRenderer meshRenderer;
  final MeshFrameParameters Function(Size logicalSize) buildFrameParameters;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    meshRenderer.paintMeshFrame(canvas, buildFrameParameters(size));
  }

  @override
  bool shouldRepaint(MeshViewerPainter oldDelegate) {
    return oldDelegate.meshRenderer != meshRenderer ||
        oldDelegate.buildFrameParameters != buildFrameParameters;
  }
}
