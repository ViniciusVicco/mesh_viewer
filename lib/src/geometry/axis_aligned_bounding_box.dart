import 'dart:math';
import 'dart:typed_data';

/// Axis-aligned bounds around mesh positions.
final class AxisAlignedBoundingBox {
  /// Creates bounds from six coordinate limits.
  const AxisAlignedBoundingBox({
    required this.minimumX,
    required this.minimumY,
    required this.minimumZ,
    required this.maximumX,
    required this.maximumY,
    required this.maximumZ,
  });

  /// Computes bounds around interleaved XYZ positions.
  factory AxisAlignedBoundingBox.enclosingPositions(
    Float32List interleavedXyzPositions,
  ) {
    if (interleavedXyzPositions.length < 3) {
      return const AxisAlignedBoundingBox(
        minimumX: 0,
        minimumY: 0,
        minimumZ: 0,
        maximumX: 0,
        maximumY: 0,
        maximumZ: 0,
      );
    }
    var minimumX = double.infinity;
    var minimumY = double.infinity;
    var minimumZ = double.infinity;
    var maximumX = double.negativeInfinity;
    var maximumY = double.negativeInfinity;
    var maximumZ = double.negativeInfinity;
    for (
      var positionIndex = 0;
      positionIndex + 2 < interleavedXyzPositions.length;
      positionIndex += 3
    ) {
      final x = interleavedXyzPositions[positionIndex];
      final y = interleavedXyzPositions[positionIndex + 1];
      final z = interleavedXyzPositions[positionIndex + 2];
      if (x < minimumX) minimumX = x;
      if (y < minimumY) minimumY = y;
      if (z < minimumZ) minimumZ = z;
      if (x > maximumX) maximumX = x;
      if (y > maximumY) maximumY = y;
      if (z > maximumZ) maximumZ = z;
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

  /// Computes bounds around vertices referenced by triangle indices.
  factory AxisAlignedBoundingBox.enclosingReferencedPositions(
    Float32List interleavedXyzPositions,
    Uint32List triangleVertexIndices,
  ) {
    if (triangleVertexIndices.isEmpty) {
      return const AxisAlignedBoundingBox(
        minimumX: 0,
        minimumY: 0,
        minimumZ: 0,
        maximumX: 0,
        maximumY: 0,
        maximumZ: 0,
      );
    }
    var minimumX = double.infinity;
    var minimumY = double.infinity;
    var minimumZ = double.infinity;
    var maximumX = double.negativeInfinity;
    var maximumY = double.negativeInfinity;
    var maximumZ = double.negativeInfinity;
    for (final vertexIndex in triangleVertexIndices) {
      final positionOffset = vertexIndex * 3;
      final x = interleavedXyzPositions[positionOffset];
      final y = interleavedXyzPositions[positionOffset + 1];
      final z = interleavedXyzPositions[positionOffset + 2];
      if (x < minimumX) minimumX = x;
      if (y < minimumY) minimumY = y;
      if (z < minimumZ) minimumZ = z;
      if (x > maximumX) maximumX = x;
      if (y > maximumY) maximumY = y;
      if (z > maximumZ) maximumZ = z;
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

  /// Smallest radius used for degenerate meshes.
  static const double minimumBoundingSphereRadius = 1e-6;

  /// Minimum X coordinate.
  final double minimumX;

  /// Minimum Y coordinate.
  final double minimumY;

  /// Minimum Z coordinate.
  final double minimumZ;

  /// Maximum X coordinate.
  final double maximumX;

  /// Maximum Y coordinate.
  final double maximumY;

  /// Maximum Z coordinate.
  final double maximumZ;

  /// Center X coordinate.
  double get centerX => (minimumX + maximumX) / 2;

  /// Center Y coordinate.
  double get centerY => (minimumY + maximumY) / 2;

  /// Center Z coordinate.
  double get centerZ => (minimumZ + maximumZ) / 2;

  /// Diagonal length across the bounds.
  double get diagonalLength {
    final extentX = maximumX - minimumX;
    final extentY = maximumY - minimumY;
    final extentZ = maximumZ - minimumZ;
    return sqrt(extentX * extentX + extentY * extentY + extentZ * extentZ);
  }

  /// Radius of a sphere enclosing the bounds.
  double get boundingSphereRadius =>
      max(diagonalLength / 2, minimumBoundingSphereRadius);

  /// Returns these bounds translated by the supplied offset.
  AxisAlignedBoundingBox translatedBy(
    double offsetX,
    double offsetY,
    double offsetZ,
  ) {
    return AxisAlignedBoundingBox(
      minimumX: minimumX + offsetX,
      minimumY: minimumY + offsetY,
      minimumZ: minimumZ + offsetZ,
      maximumX: maximumX + offsetX,
      maximumY: maximumY + offsetY,
      maximumZ: maximumZ + offsetZ,
    );
  }
}
