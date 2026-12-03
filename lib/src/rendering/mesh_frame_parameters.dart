import 'dart:math';
import 'dart:ui';

import 'package:mesh_viewer/src/camera/orbit_camera_matrices.dart';
import 'package:mesh_viewer/src/rendering/mesh_viewer_style.dart';

final class MeshFrameParameters {
  const MeshFrameParameters({
    required this.logicalViewportSize,
    required this.devicePixelRatio,
    required this.cameraMatrices,
    required this.style,
  });

  static const int maximumRenderTargetLongestSideInPixels = 2048;

  final Size logicalViewportSize;
  final double devicePixelRatio;
  final OrbitCameraMatrices cameraMatrices;
  final MeshViewerStyle style;

  double get physicalPixelsPerLogicalPixel {
    final longestLogicalSide = max(
      logicalViewportSize.width,
      logicalViewportSize.height,
    );
    if (longestLogicalSide <= 0) return devicePixelRatio;
    final uncappedLongestPhysicalSide = longestLogicalSide * devicePixelRatio;
    if (uncappedLongestPhysicalSide <= maximumRenderTargetLongestSideInPixels) {
      return devicePixelRatio;
    }
    return maximumRenderTargetLongestSideInPixels / longestLogicalSide;
  }

  int get physicalRenderWidth => max(
    1,
    (logicalViewportSize.width * physicalPixelsPerLogicalPixel).round(),
  );

  int get physicalRenderHeight => max(
    1,
    (logicalViewportSize.height * physicalPixelsPerLogicalPixel).round(),
  );
}
