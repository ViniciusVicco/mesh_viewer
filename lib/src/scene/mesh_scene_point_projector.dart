import 'package:mesh_viewer/src/camera/orbit_camera_matrices.dart';
import 'package:vector_math/vector_math_64.dart';

/// Projects scene-space points to logical viewport coordinates.
///
/// Uses the same projection as the canvas mesh renderer, but starts from the
/// scene view matrix instead of the model view matrix.
final class MeshScenePointProjector {
  /// Creates a projector for one camera and viewport.
  MeshScenePointProjector({
    required OrbitCameraMatrices cameraMatrices,
    required double logicalViewportWidth,
    required double logicalViewportHeight,
  }) : _sceneViewMatrix = cameraMatrices.sceneViewMatrix,
       _projectionScaleX = cameraMatrices.projectionMatrix.storage[0],
       _projectionScaleY = cameraMatrices.projectionMatrix.storage[5],
       _nearPlaneDistance = cameraMatrices.nearPlaneDistance,
       _halfViewportWidth = logicalViewportWidth / 2,
       _halfViewportHeight = logicalViewportHeight / 2;

  static const double _clipDistanceRelativeMargin = 1e-6;
  static const double _clipDistanceAbsoluteMargin = 1e-9;

  final Matrix4 _sceneViewMatrix;
  final double _projectionScaleX;
  final double _projectionScaleY;
  final double _nearPlaneDistance;
  final double _halfViewportWidth;
  final double _halfViewportHeight;

  /// Logical viewport position of [scenePoint], or null when the point is not
  /// in front of the near plane.
  ({double x, double y})? projectScenePointToLogicalScreen(Vector3 scenePoint) {
    final viewPoint = _sceneViewMatrix.transformed3(scenePoint);
    final viewDistance = -viewPoint.z;
    if (!(viewDistance > _nearPlaneDistance)) return null;
    final inverseViewDistance = 1 / viewDistance;
    return (
      x:
          _halfViewportWidth +
          viewPoint.x *
              _projectionScaleX *
              inverseViewDistance *
              _halfViewportWidth,
      y:
          _halfViewportHeight -
          viewPoint.y *
              _projectionScaleY *
              inverseViewDistance *
              _halfViewportHeight,
    );
  }

  /// Keeps the part of the segment in front of the near plane.
  ///
  /// Returns scene-space end points, or null when the whole segment is behind
  /// the near plane.
  (Vector3, Vector3)? clipSceneSegmentToNearPlane(Vector3 start, Vector3 end) {
    final clipDistance =
        _nearPlaneDistance +
        _nearPlaneDistance * _clipDistanceRelativeMargin +
        _clipDistanceAbsoluteMargin;
    final startClearance =
        -_sceneViewMatrix.transformed3(start).z - clipDistance;
    final endClearance = -_sceneViewMatrix.transformed3(end).z - clipDistance;
    if (!startClearance.isFinite || !endClearance.isFinite) return null;
    if (startClearance < 0 && endClearance < 0) return null;
    if (startClearance >= 0 && endClearance >= 0) return (start, end);
    final crossingFraction = startClearance / (startClearance - endClearance);
    final crossingPoint = start + (end - start) * crossingFraction;
    return startClearance < 0 ? (crossingPoint, end) : (start, crossingPoint);
  }
}
