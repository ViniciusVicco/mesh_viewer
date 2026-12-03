import 'dart:math';
import 'dart:typed_data';

import 'package:mesh_viewer/src/geometry/indexed_triangle_mesh.dart';

final class AreaWeightedVertexNormals {
  const AreaWeightedVertexNormals({
    required this.vertexNormals,
    required this.totalSurfaceArea,
  });

  final Float32List vertexNormals;
  final double totalSurfaceArea;
}

final class AreaWeightedVertexNormalCalculator {
  const AreaWeightedVertexNormalCalculator();

  static const double fallbackNormalX = 0;
  static const double fallbackNormalY = 1;
  static const double fallbackNormalZ = 0;

  AreaWeightedVertexNormals calculateVertexNormals(IndexedTriangleMesh mesh) {
    final vertexPositions = mesh.vertexPositions;
    final triangleVertexIndices = mesh.triangleVertexIndices;
    final accumulatedNormals = Float64List(vertexPositions.length);
    var doubledTotalSurfaceArea = 0.0;

    for (
      var cornerIndex = 0;
      cornerIndex + 2 < triangleVertexIndices.length;
      cornerIndex += 3
    ) {
      final firstOffset = triangleVertexIndices[cornerIndex] * 3;
      final secondOffset = triangleVertexIndices[cornerIndex + 1] * 3;
      final thirdOffset = triangleVertexIndices[cornerIndex + 2] * 3;
      final firstEdgeX =
          vertexPositions[secondOffset] - vertexPositions[firstOffset];
      final firstEdgeY =
          vertexPositions[secondOffset + 1] - vertexPositions[firstOffset + 1];
      final firstEdgeZ =
          vertexPositions[secondOffset + 2] - vertexPositions[firstOffset + 2];
      final secondEdgeX =
          vertexPositions[thirdOffset] - vertexPositions[firstOffset];
      final secondEdgeY =
          vertexPositions[thirdOffset + 1] - vertexPositions[firstOffset + 1];
      final secondEdgeZ =
          vertexPositions[thirdOffset + 2] - vertexPositions[firstOffset + 2];
      final crossX = firstEdgeY * secondEdgeZ - firstEdgeZ * secondEdgeY;
      final crossY = firstEdgeZ * secondEdgeX - firstEdgeX * secondEdgeZ;
      final crossZ = firstEdgeX * secondEdgeY - firstEdgeY * secondEdgeX;
      doubledTotalSurfaceArea += sqrt(
        crossX * crossX + crossY * crossY + crossZ * crossZ,
      );
      for (final vertexOffset in [firstOffset, secondOffset, thirdOffset]) {
        accumulatedNormals[vertexOffset] += crossX;
        accumulatedNormals[vertexOffset + 1] += crossY;
        accumulatedNormals[vertexOffset + 2] += crossZ;
      }
    }

    final vertexNormals = Float32List(vertexPositions.length);
    for (
      var normalOffset = 0;
      normalOffset + 2 < accumulatedNormals.length;
      normalOffset += 3
    ) {
      final normalX = accumulatedNormals[normalOffset];
      final normalY = accumulatedNormals[normalOffset + 1];
      final normalZ = accumulatedNormals[normalOffset + 2];
      final normalLength = sqrt(
        normalX * normalX + normalY * normalY + normalZ * normalZ,
      );
      if (normalLength > 0) {
        vertexNormals[normalOffset] = normalX / normalLength;
        vertexNormals[normalOffset + 1] = normalY / normalLength;
        vertexNormals[normalOffset + 2] = normalZ / normalLength;
      } else {
        vertexNormals[normalOffset] = fallbackNormalX;
        vertexNormals[normalOffset + 1] = fallbackNormalY;
        vertexNormals[normalOffset + 2] = fallbackNormalZ;
      }
    }

    return AreaWeightedVertexNormals(
      vertexNormals: vertexNormals,
      totalSurfaceArea: doubledTotalSurfaceArea / 2,
    );
  }
}
