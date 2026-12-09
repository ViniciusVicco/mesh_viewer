import 'dart:math';

import 'package:mesh_viewer/src/geometry/axis_aligned_bounding_box.dart';
import 'package:mesh_viewer/src/scene/mesh_rotation_pivot.dart';
import 'package:mesh_viewer/src/scene/mesh_up_axis.dart';
import 'package:vector_math/vector_math_64.dart';

/// Relation between the centered mesh model space and the scene space, where
/// scene Y always points up.
final class MeshSceneFrame {
  const MeshSceneFrame._({
    required this.upAxis,
    required this.modelToSceneMatrix,
    required this.sceneToModelMatrix,
    required this.sceneBoundingBox,
    required this.rotationPivotInScene,
    required this.rotationPivotInModel,
  });

  /// Builds the frame for a centered model box, an up axis and a pivot.
  ///
  /// Throws an [ArgumentError] when [upAxis] is [MeshUpAxis.automatic]. Resolve
  /// it to [MeshUpAxis.y] or [MeshUpAxis.z] first.
  factory MeshSceneFrame.fromCenteredModelBoundingBox({
    required AxisAlignedBoundingBox centeredModelBoundingBox,
    required MeshUpAxis upAxis,
    required MeshRotationPivot rotationPivot,
  }) {
    final modelToSceneMatrix = switch (upAxis) {
      MeshUpAxis.y => Matrix4.identity(),
      MeshUpAxis.z => Matrix4.rotationX(-pi / 2),
      MeshUpAxis.automatic => throw ArgumentError.value(
        upAxis,
        'upAxis',
        'Resolve automatic to y or z before building a scene frame.',
      ),
    };
    final sceneToModelMatrix = Matrix4.copy(modelToSceneMatrix)..invert();
    final sceneBoundingBox = _enclosingTransformedCorners(
      centeredModelBoundingBox,
      modelToSceneMatrix,
    );
    final rotationPivotInScene = switch (rotationPivot) {
      MeshRotationPivot.center => Vector3.zero(),
      MeshRotationPivot.bottomCenter => Vector3(
        0,
        sceneBoundingBox.minimumY,
        0,
      ),
    };
    return MeshSceneFrame._(
      upAxis: upAxis,
      modelToSceneMatrix: modelToSceneMatrix,
      sceneToModelMatrix: sceneToModelMatrix,
      sceneBoundingBox: sceneBoundingBox,
      rotationPivotInScene: rotationPivotInScene,
      rotationPivotInModel: sceneToModelMatrix.transformed3(
        rotationPivotInScene,
      ),
    );
  }

  /// File axis that points up in this frame. Always [MeshUpAxis.y] or
  /// [MeshUpAxis.z].
  final MeshUpAxis upAxis;

  /// Rotation from model space to scene space. Identity when Y is up.
  final Matrix4 modelToSceneMatrix;

  /// Rotation from scene space back to model space.
  final Matrix4 sceneToModelMatrix;

  /// Bounds of the mesh in scene space.
  final AxisAlignedBoundingBox sceneBoundingBox;

  /// Point the camera orbits by default, in scene space.
  final Vector3 rotationPivotInScene;

  /// Point the camera orbits by default, in centered model space.
  final Vector3 rotationPivotInModel;

  /// Lowest scene Y of the mesh, where the ground plane sits.
  double get groundHeightInScene => sceneBoundingBox.minimumY;

  /// Sphere radius around the pivot that still encloses the whole mesh box.
  double get framingBoundingSphereRadius {
    var farthestCornerDistance = 0.0;
    for (final x in [sceneBoundingBox.minimumX, sceneBoundingBox.maximumX]) {
      for (final y in [sceneBoundingBox.minimumY, sceneBoundingBox.maximumY]) {
        for (final z in [
          sceneBoundingBox.minimumZ,
          sceneBoundingBox.maximumZ,
        ]) {
          farthestCornerDistance = max(
            farthestCornerDistance,
            rotationPivotInScene.distanceTo(Vector3(x, y, z)),
          );
        }
      }
    }
    return max(
      farthestCornerDistance,
      AxisAlignedBoundingBox.minimumBoundingSphereRadius,
    );
  }

  /// Converts a centered model point to scene space.
  Vector3 modelPointToScene(Vector3 modelPoint) =>
      modelToSceneMatrix.transformed3(modelPoint);

  /// Converts a scene point to centered model space.
  Vector3 scenePointToModel(Vector3 scenePoint) =>
      sceneToModelMatrix.transformed3(scenePoint);

  static AxisAlignedBoundingBox _enclosingTransformedCorners(
    AxisAlignedBoundingBox modelBoundingBox,
    Matrix4 modelToSceneMatrix,
  ) {
    var minimumX = double.infinity;
    var minimumY = double.infinity;
    var minimumZ = double.infinity;
    var maximumX = double.negativeInfinity;
    var maximumY = double.negativeInfinity;
    var maximumZ = double.negativeInfinity;
    for (final x in [modelBoundingBox.minimumX, modelBoundingBox.maximumX]) {
      for (final y in [modelBoundingBox.minimumY, modelBoundingBox.maximumY]) {
        for (final z in [
          modelBoundingBox.minimumZ,
          modelBoundingBox.maximumZ,
        ]) {
          final corner = modelToSceneMatrix.transformed3(Vector3(x, y, z));
          minimumX = min(minimumX, corner.x);
          minimumY = min(minimumY, corner.y);
          minimumZ = min(minimumZ, corner.z);
          maximumX = max(maximumX, corner.x);
          maximumY = max(maximumY, corner.y);
          maximumZ = max(maximumZ, corner.z);
        }
      }
    }
    return AxisAlignedBoundingBox(
      minimumX: minimumX,
      minimumY: minimumY,
      minimumZ: minimumZ,
      maximumX: maximumX,
      maximumY: maximumY,
      maximumZ: maximumZ,
    );
  }
}
