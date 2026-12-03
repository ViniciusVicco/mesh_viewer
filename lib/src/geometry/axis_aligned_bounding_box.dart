import 'dart:math';
import 'dart:typed_data';

final class AxisAlignedBoundingBox {
  const AxisAlignedBoundingBox({
    required this.minimumX,
    required this.minimumY,
    required this.minimumZ,
    required this.maximumX,
    required this.maximumY,
    required this.maximumZ,
  });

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

  static const double minimumBoundingSphereRadius = 1e-6;

  final double minimumX;
  final double minimumY;
  final double minimumZ;
  final double maximumX;
  final double maximumY;
  final double maximumZ;

  double get centerX => (minimumX + maximumX) / 2;

  double get centerY => (minimumY + maximumY) / 2;

  double get centerZ => (minimumZ + maximumZ) / 2;

  double get diagonalLength {
    final extentX = maximumX - minimumX;
    final extentY = maximumY - minimumY;
    final extentZ = maximumZ - minimumZ;
    return sqrt(extentX * extentX + extentY * extentY + extentZ * extentZ);
  }

  double get boundingSphereRadius =>
      max(diagonalLength / 2, minimumBoundingSphereRadius);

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
