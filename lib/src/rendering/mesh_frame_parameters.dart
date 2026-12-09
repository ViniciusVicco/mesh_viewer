import 'dart:math';
import 'dart:ui';

import 'package:mesh_viewer/src/camera/orbit_camera_matrices.dart';
import 'package:mesh_viewer/src/rendering/mesh_viewer_style.dart';
import 'package:mesh_viewer/src/scene/mesh_scene_frame.dart';
import 'package:vector_math/vector_math_64.dart' show Vector3;

final class MeshFrameParameters {
  const MeshFrameParameters({
    required this.logicalViewportSize,
    required this.devicePixelRatio,
    required this.cameraMatrices,
    required this.style,
    required this.sceneFrame,
    required this.cameraTargetInScene,
  });

  static const int maximumRenderTargetLongestSideInPixels = 2048;

  final Size logicalViewportSize;
  final double devicePixelRatio;
  final OrbitCameraMatrices cameraMatrices;
  final MeshViewerStyle style;

  /// Relation between model space and scene space for this frame.
  final MeshSceneFrame sceneFrame;

  /// Point the camera looks at, in scene space.
  final Vector3 cameraTargetInScene;

  /// Copy of these parameters with a transparent mesh background, for
  /// renderers that draw over a background painted by the caller.
  MeshFrameParameters withTransparentMeshBackground() {
    return MeshFrameParameters(
      logicalViewportSize: logicalViewportSize,
      devicePixelRatio: devicePixelRatio,
      cameraMatrices: cameraMatrices,
      style: style.copyWith(backgroundColor: const Color(0x00000000)),
      sceneFrame: sceneFrame,
      cameraTargetInScene: cameraTargetInScene,
    );
  }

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
