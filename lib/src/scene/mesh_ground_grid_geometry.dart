import 'dart:math';

import 'package:mesh_viewer/src/geometry/axis_aligned_bounding_box.dart';
import 'package:vector_math/vector_math_64.dart';

/// Square ground grid under a mesh, laid out in scene space.
final class MeshGroundGridGeometry {
  const MeshGroundGridGeometry._({
    required this.gridCenterX,
    required this.gridCenterZ,
    required this.groundHeight,
    required this.gridHalfExtent,
    required this.gridStep,
  });

  /// Builds the grid for a scene box.
  ///
  /// The grid extent is twice the largest horizontal extent of the box. A tall,
  /// thin or tiny box falls back to half its height, then to a minimal extent.
  factory MeshGroundGridGeometry.forSceneBoundingBox(
    AxisAlignedBoundingBox sceneBoundingBox,
  ) {
    final horizontalExtent = max(
      sceneBoundingBox.maximumX - sceneBoundingBox.minimumX,
      sceneBoundingBox.maximumZ - sceneBoundingBox.minimumZ,
    );
    final height = sceneBoundingBox.maximumY - sceneBoundingBox.minimumY;
    final measuredExtent =
        2 * max(horizontalExtent, height * minimumGroundExtentToHeightRatio);
    final gridExtent = measuredExtent.isFinite
        ? max(measuredExtent, minimumGridStep * 10)
        : minimumGridStep * 10;
    return MeshGroundGridGeometry._(
      gridCenterX: sceneBoundingBox.centerX,
      gridCenterZ: sceneBoundingBox.centerZ,
      groundHeight: sceneBoundingBox.minimumY,
      gridHalfExtent: gridExtent / 2,
      gridStep: roundGridStepNear(gridExtent / 10),
    );
  }

  /// Smallest grid step, also returned for invalid approximate steps.
  static const double minimumGridStep = 1e-6;

  /// Upper bound of grid lines drawn along each direction.
  static const int maximumLineCountPerDirection = 41;

  /// Share of the box height used as horizontal extent for tall, thin boxes.
  static const double minimumGroundExtentToHeightRatio = 0.5;

  /// Scene X of the grid center.
  final double gridCenterX;

  /// Scene Z of the grid center.
  final double gridCenterZ;

  /// Scene Y where the grid lies.
  final double groundHeight;

  /// Half of the grid extent along X and Z.
  final double gridHalfExtent;

  /// Distance between two neighboring grid lines.
  final double gridStep;

  /// Rounds a step to 1, 2 or 5 times a power of ten.
  ///
  /// Returns [minimumGridStep] when the value is not finite or not positive.
  static double roundGridStepNear(double approximateGridStep) {
    if (!approximateGridStep.isFinite || approximateGridStep <= 0) {
      return minimumGridStep;
    }
    final exponent = (log(approximateGridStep) / ln10).floor();
    final powerOfTen = pow(10, exponent).toDouble();
    final mantissa = approximateGridStep / powerOfTen;
    final roundedMantissa = switch (mantissa) {
      < 1.5 => 1,
      < 3.5 => 2,
      < 7.5 => 5,
      _ => 10,
    };
    return max(roundedMantissa * powerOfTen, minimumGridStep);
  }

  /// Grid lines as start and end points in scene space.
  List<(Vector3, Vector3)> buildLineSegmentsInScene() {
    final lineCountEachSide = min(
      (maximumLineCountPerDirection - 1) ~/ 2,
      (gridHalfExtent / gridStep + 1e-9).floor(),
    );
    final lineHalfLength = lineCountEachSide * gridStep;
    final lineSegments = <(Vector3, Vector3)>[];
    for (var index = -lineCountEachSide; index <= lineCountEachSide; index++) {
      final offset = index * gridStep;
      lineSegments.add((
        Vector3(
          gridCenterX + offset,
          groundHeight,
          gridCenterZ - lineHalfLength,
        ),
        Vector3(
          gridCenterX + offset,
          groundHeight,
          gridCenterZ + lineHalfLength,
        ),
      ));
      lineSegments.add((
        Vector3(
          gridCenterX - lineHalfLength,
          groundHeight,
          gridCenterZ + offset,
        ),
        Vector3(
          gridCenterX + lineHalfLength,
          groundHeight,
          gridCenterZ + offset,
        ),
      ));
    }
    return lineSegments;
  }
}
