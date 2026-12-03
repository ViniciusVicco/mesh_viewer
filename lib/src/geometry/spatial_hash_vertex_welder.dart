import 'dart:math';
import 'dart:typed_data';

import 'package:mesh_viewer/src/geometry/axis_aligned_bounding_box.dart';
import 'package:mesh_viewer/src/geometry/indexed_triangle_mesh.dart';
import 'package:mesh_viewer/src/geometry/triangle_soup.dart';

final class SpatialHashVertexWelder {
  const SpatialHashVertexWelder({this.relativeWeldTolerance = 1e-6});

  static const double minimumWeldCellSize = 1e-12;
  static const int minimumUniqueVertexCapacity = 16;
  static const int emptyHashTableSlot = -1;

  final double relativeWeldTolerance;

  IndexedTriangleMesh weldTriangleSoup(TriangleSoup triangleSoup) {
    final cornerPositions = triangleSoup.cornerPositions;
    final cornerCount = cornerPositions.length ~/ 3;
    final soupBoundingBox = AxisAlignedBoundingBox.enclosingPositions(
      cornerPositions,
    );
    final weldCellSize = max(
      soupBoundingBox.diagonalLength * relativeWeldTolerance,
      minimumWeldCellSize,
    );
    final inverseWeldCellSize = 1 / weldCellSize;

    var hashTableLength = 1;
    while (hashTableLength <= cornerCount) {
      hashTableLength <<= 1;
    }
    final hashTableMask = hashTableLength - 1;
    final hashTableVertexIndices = Int32List(hashTableLength)
      ..fillRange(0, hashTableLength, emptyHashTableSlot);

    var uniqueVertexCapacity = max(
      cornerCount ~/ 4,
      minimumUniqueVertexCapacity,
    );
    var uniqueQuantizedKeys = Int32List(uniqueVertexCapacity * 3);
    var uniquePositions = Float32List(uniqueVertexCapacity * 3);
    final triangleVertexIndices = Uint32List(cornerCount);
    var uniqueVertexCount = 0;

    for (var cornerIndex = 0; cornerIndex < cornerCount; cornerIndex++) {
      final positionOffset = cornerIndex * 3;
      final x = cornerPositions[positionOffset];
      final y = cornerPositions[positionOffset + 1];
      final z = cornerPositions[positionOffset + 2];
      final quantizedX = ((x - soupBoundingBox.minimumX) * inverseWeldCellSize)
          .round();
      final quantizedY = ((y - soupBoundingBox.minimumY) * inverseWeldCellSize)
          .round();
      final quantizedZ = ((z - soupBoundingBox.minimumZ) * inverseWeldCellSize)
          .round();
      var hashTableSlot =
          ((quantizedX * 73856093) ^
              (quantizedY * 19349663) ^
              (quantizedZ * 83492791)) &
          hashTableMask;

      while (true) {
        final existingVertexIndex = hashTableVertexIndices[hashTableSlot];
        if (existingVertexIndex == emptyHashTableSlot) {
          if (uniqueVertexCount == uniqueVertexCapacity) {
            uniqueVertexCapacity *= 2;
            uniqueQuantizedKeys = growInt32List(
              uniqueQuantizedKeys,
              uniqueVertexCapacity * 3,
            );
            uniquePositions = growFloat32List(
              uniquePositions,
              uniqueVertexCapacity * 3,
            );
          }
          final uniqueOffset = uniqueVertexCount * 3;
          uniqueQuantizedKeys[uniqueOffset] = quantizedX;
          uniqueQuantizedKeys[uniqueOffset + 1] = quantizedY;
          uniqueQuantizedKeys[uniqueOffset + 2] = quantizedZ;
          uniquePositions[uniqueOffset] = x;
          uniquePositions[uniqueOffset + 1] = y;
          uniquePositions[uniqueOffset + 2] = z;
          hashTableVertexIndices[hashTableSlot] = uniqueVertexCount;
          triangleVertexIndices[cornerIndex] = uniqueVertexCount;
          uniqueVertexCount++;
          break;
        }
        final existingOffset = existingVertexIndex * 3;
        final isSameQuantizedPosition =
            uniqueQuantizedKeys[existingOffset] == quantizedX &&
            uniqueQuantizedKeys[existingOffset + 1] == quantizedY &&
            uniqueQuantizedKeys[existingOffset + 2] == quantizedZ;
        if (isSameQuantizedPosition) {
          triangleVertexIndices[cornerIndex] = existingVertexIndex;
          break;
        }
        hashTableSlot = (hashTableSlot + 1) & hashTableMask;
      }
    }

    return IndexedTriangleMesh(
      vertexPositions: uniquePositions.sublist(0, uniqueVertexCount * 3),
      triangleVertexIndices: triangleVertexIndices,
      boundingBox: soupBoundingBox,
    );
  }

  static Int32List growInt32List(Int32List source, int newLength) {
    return Int32List(newLength)..setRange(0, source.length, source);
  }

  static Float32List growFloat32List(Float32List source, int newLength) {
    return Float32List(newLength)..setRange(0, source.length, source);
  }
}
