import 'dart:math';

import 'package:mesh_viewer/src/geometry/axis_aligned_bounding_box.dart';
import 'package:mesh_viewer/src/geometry/indexed_triangle_mesh.dart';
import 'package:mesh_viewer/src/scene/mesh_up_axis.dart';
import 'package:mesh_viewer/src/scene/mesh_up_axis_detection.dart';

/// Guesses whether file Y or file Z points up by comparing flat base areas.
///
/// A triangle belongs to the flat base of an axis when its three vertices lie
/// near the minimum of that axis and its face normal is nearly parallel to it.
final class MeshUpAxisDetector {
  /// Creates a detector.
  const MeshUpAxisDetector();

  /// Base tolerance as a fraction of the box height on the candidate axis.
  static const double baseHeightToleranceRatio = 0.005;

  /// Smallest base tolerance as a fraction of the box diagonal.
  static const double minimumToleranceToDiagonalRatio = 1e-6;

  /// Smallest absolute normal component on the axis for a flat-base triangle.
  static const double minimumFlatNormalComponent = 0.9;

  /// Smallest confidence for a detection to be confident.
  static const double minimumConfidence = 0.5;

  /// Smallest winning base area as a fraction of the box face area.
  static const double minimumBaseAreaToFootprintRatio = 0.01;

  /// Detects the up axis of [fileSpaceMesh], which must still be in file space.
  MeshUpAxisDetection detectUpAxis(IndexedTriangleMesh fileSpaceMesh) {
    final triangleVertexIndices = fileSpaceMesh.triangleVertexIndices;
    if (triangleVertexIndices.length < 3) {
      return MeshUpAxisDetection.notDetected;
    }
    final vertexPositions = fileSpaceMesh.vertexPositions;
    final bounds = AxisAlignedBoundingBox.enclosingReferencedPositions(
      vertexPositions,
      triangleVertexIndices,
    );
    final extentX = bounds.maximumX - bounds.minimumX;
    final extentY = bounds.maximumY - bounds.minimumY;
    final extentZ = bounds.maximumZ - bounds.minimumZ;
    final minimumToleranceDistance =
        bounds.diagonalLength * minimumToleranceToDiagonalRatio;
    final yBaseLimit =
        bounds.minimumY +
        max(extentY * baseHeightToleranceRatio, minimumToleranceDistance);
    final zBaseLimit =
        bounds.minimumZ +
        max(extentZ * baseHeightToleranceRatio, minimumToleranceDistance);

    var yFlatBaseArea = 0.0;
    var zFlatBaseArea = 0.0;
    for (
      var indexOffset = 0;
      indexOffset + 2 < triangleVertexIndices.length;
      indexOffset += 3
    ) {
      final firstOffset = triangleVertexIndices[indexOffset] * 3;
      final secondOffset = triangleVertexIndices[indexOffset + 1] * 3;
      final thirdOffset = triangleVertexIndices[indexOffset + 2] * 3;
      final firstY = vertexPositions[firstOffset + 1];
      final secondY = vertexPositions[secondOffset + 1];
      final thirdY = vertexPositions[thirdOffset + 1];
      final firstZ = vertexPositions[firstOffset + 2];
      final secondZ = vertexPositions[secondOffset + 2];
      final thirdZ = vertexPositions[thirdOffset + 2];
      final isNearYBase =
          firstY <= yBaseLimit && secondY <= yBaseLimit && thirdY <= yBaseLimit;
      final isNearZBase =
          firstZ <= zBaseLimit && secondZ <= zBaseLimit && thirdZ <= zBaseLimit;
      if (!isNearYBase && !isNearZBase) continue;

      final firstX = vertexPositions[firstOffset];
      final edgeOneX = vertexPositions[secondOffset] - firstX;
      final edgeOneY = secondY - firstY;
      final edgeOneZ = secondZ - firstZ;
      final edgeTwoX = vertexPositions[thirdOffset] - firstX;
      final edgeTwoY = thirdY - firstY;
      final edgeTwoZ = thirdZ - firstZ;
      final crossX = edgeOneY * edgeTwoZ - edgeOneZ * edgeTwoY;
      final crossY = edgeOneZ * edgeTwoX - edgeOneX * edgeTwoZ;
      final crossZ = edgeOneX * edgeTwoY - edgeOneY * edgeTwoX;
      final crossLength = sqrt(
        crossX * crossX + crossY * crossY + crossZ * crossZ,
      );
      if (!(crossLength > 0)) continue;
      final triangleArea = crossLength / 2;
      if (isNearYBase &&
          crossY.abs() / crossLength >= minimumFlatNormalComponent) {
        yFlatBaseArea += triangleArea;
      }
      if (isNearZBase &&
          crossZ.abs() / crossLength >= minimumFlatNormalComponent) {
        zFlatBaseArea += triangleArea;
      }
    }

    final isZWinner = zFlatBaseArea > yFlatBaseArea;
    final winnerArea = isZWinner ? zFlatBaseArea : yFlatBaseArea;
    final otherArea = isZWinner ? yFlatBaseArea : zFlatBaseArea;
    final confidence = winnerArea == 0
        ? 0.0
        : (winnerArea - otherArea) / winnerArea;
    final winnerBoxFaceArea = isZWinner ? extentX * extentY : extentX * extentZ;
    final isConfident =
        confidence >= minimumConfidence &&
        winnerArea >= winnerBoxFaceArea * minimumBaseAreaToFootprintRatio;
    return MeshUpAxisDetection(
      detectedUpAxis: isZWinner ? MeshUpAxis.z : MeshUpAxis.y,
      confidence: confidence,
      isConfident: isConfident,
    );
  }
}
