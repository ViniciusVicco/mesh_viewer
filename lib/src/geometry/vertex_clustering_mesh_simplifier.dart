import 'dart:math';
import 'dart:typed_data';

import 'package:mesh_viewer/src/geometry/area_weighted_vertex_normal_calculator.dart';
import 'package:mesh_viewer/src/geometry/axis_aligned_bounding_box.dart';
import 'package:mesh_viewer/src/geometry/indexed_triangle_mesh.dart';

final class VertexClusteringMeshSimplifier {
  const VertexClusteringMeshSimplifier();

  static const int maximumCellSizeSearchRounds = 10;
  static const double smallestCellSizeRelativeToDiagonal = 1e-4;
  static const double largestCellSizeRelativeToDiagonal = 0.1;
  static const int emptyHashTableSlot = -1;

  IndexedTriangleMesh simplifyToTriangleBudget(
    IndexedTriangleMesh mesh, {
    required int maximumTriangleCount,
  }) {
    if (mesh.triangleCount <= maximumTriangleCount) return mesh;
    final diagonalLength = mesh.boundingBox.diagonalLength;
    if (diagonalLength <= 0) return mesh;

    var smallerCellSize = diagonalLength * smallestCellSizeRelativeToDiagonal;
    var largerCellSize = diagonalLength * largestCellSizeRelativeToDiagonal;
    IndexedTriangleMesh? smallestCellMeshWithinBudget;
    for (
      var searchRound = 0;
      searchRound < maximumCellSizeSearchRounds;
      searchRound++
    ) {
      final candidateCellSize = sqrt(smallerCellSize * largerCellSize);
      final candidateMesh = clusterVerticesIntoCells(mesh, candidateCellSize);
      if (candidateMesh.triangleCount <= maximumTriangleCount) {
        smallestCellMeshWithinBudget = candidateMesh;
        largerCellSize = candidateCellSize;
      } else {
        smallerCellSize = candidateCellSize;
      }
    }
    final simplifiedMesh =
        smallestCellMeshWithinBudget ??
        clusterVerticesIntoCells(mesh, largerCellSize);
    final simplifiedNormals = const AreaWeightedVertexNormalCalculator()
        .calculateVertexNormals(simplifiedMesh);
    return simplifiedMesh.copyWithVertexNormals(
      simplifiedNormals.vertexNormals,
    );
  }

  IndexedTriangleMesh clusterVerticesIntoCells(
    IndexedTriangleMesh mesh,
    double cellSize,
  ) {
    final vertexPositions = mesh.vertexPositions;
    final vertexCount = mesh.vertexCount;
    final sourceTriangleVertexIndices = mesh.triangleVertexIndices;
    final referencedVertex = Uint8List(vertexCount);
    for (final sourceVertex in sourceTriangleVertexIndices) {
      referencedVertex[sourceVertex] = 1;
    }
    final boundingBox = mesh.boundingBox;
    final inverseCellSize = 1 / cellSize;

    var hashTableLength = 1;
    while (hashTableLength <= vertexCount) {
      hashTableLength <<= 1;
    }
    final hashTableMask = hashTableLength - 1;
    final hashTableClusterIndices = Int32List(hashTableLength)
      ..fillRange(0, hashTableLength, emptyHashTableSlot);
    final clusterCellKeys = Int32List(vertexCount * 3);
    final clusterPositionSums = Float64List(vertexCount * 3);
    final sourceVertexColorsRgba = mesh.vertexColorsRgba;
    final clusterColorSums = sourceVertexColorsRgba == null
        ? null
        : Int64List(vertexCount * IndexedTriangleMesh.colorChannelCount);
    final clusterVertexCounts = Int32List(vertexCount);
    final vertexClusterIndices = Int32List(vertexCount);
    var clusterCount = 0;

    for (
      var vertexIndex = 0, positionOffset = 0;
      vertexIndex < vertexCount;
      vertexIndex++, positionOffset += 3
    ) {
      if (referencedVertex[vertexIndex] == 0) continue;
      final x = vertexPositions[positionOffset];
      final y = vertexPositions[positionOffset + 1];
      final z = vertexPositions[positionOffset + 2];
      final cellX = ((x - boundingBox.minimumX) * inverseCellSize).floor();
      final cellY = ((y - boundingBox.minimumY) * inverseCellSize).floor();
      final cellZ = ((z - boundingBox.minimumZ) * inverseCellSize).floor();
      var hashTableSlot =
          ((cellX * 73856093) ^ (cellY * 19349663) ^ (cellZ * 83492791)) &
          hashTableMask;
      int clusterIndex;
      while (true) {
        final existingClusterIndex = hashTableClusterIndices[hashTableSlot];
        if (existingClusterIndex == emptyHashTableSlot) {
          clusterIndex = clusterCount++;
          hashTableClusterIndices[hashTableSlot] = clusterIndex;
          clusterCellKeys[clusterIndex * 3] = cellX;
          clusterCellKeys[clusterIndex * 3 + 1] = cellY;
          clusterCellKeys[clusterIndex * 3 + 2] = cellZ;
          break;
        }
        final existingKeyOffset = existingClusterIndex * 3;
        final isSameCell =
            clusterCellKeys[existingKeyOffset] == cellX &&
            clusterCellKeys[existingKeyOffset + 1] == cellY &&
            clusterCellKeys[existingKeyOffset + 2] == cellZ;
        if (isSameCell) {
          clusterIndex = existingClusterIndex;
          break;
        }
        hashTableSlot = (hashTableSlot + 1) & hashTableMask;
      }
      vertexClusterIndices[vertexIndex] = clusterIndex;
      clusterPositionSums[clusterIndex * 3] += x;
      clusterPositionSums[clusterIndex * 3 + 1] += y;
      clusterPositionSums[clusterIndex * 3 + 2] += z;
      if (clusterColorSums != null && sourceVertexColorsRgba != null) {
        final clusterColorOffset =
            clusterIndex * IndexedTriangleMesh.colorChannelCount;
        final vertexColorOffset =
            vertexIndex * IndexedTriangleMesh.colorChannelCount;
        for (
          var channel = 0;
          channel < IndexedTriangleMesh.colorChannelCount;
          channel++
        ) {
          clusterColorSums[clusterColorOffset + channel] +=
              sourceVertexColorsRgba[vertexColorOffset + channel];
        }
      }
      clusterVertexCounts[clusterIndex]++;
    }

    final clusterPositions = Float32List(clusterCount * 3);
    final clusterColorsRgba = clusterColorSums == null
        ? null
        : Uint8List(clusterCount * IndexedTriangleMesh.colorChannelCount);
    for (var clusterIndex = 0; clusterIndex < clusterCount; clusterIndex++) {
      final memberCount = clusterVertexCounts[clusterIndex];
      final offset = clusterIndex * 3;
      clusterPositions[offset] = clusterPositionSums[offset] / memberCount;
      clusterPositions[offset + 1] =
          clusterPositionSums[offset + 1] / memberCount;
      clusterPositions[offset + 2] =
          clusterPositionSums[offset + 2] / memberCount;
      if (clusterColorsRgba != null) {
        final colorOffset =
            clusterIndex * IndexedTriangleMesh.colorChannelCount;
        for (
          var channel = 0;
          channel < IndexedTriangleMesh.colorChannelCount;
          channel++
        ) {
          clusterColorsRgba[colorOffset + channel] =
              (clusterColorSums![colorOffset + channel] / memberCount).round();
        }
      }
    }

    final allKeptTriangleVertexIndices = Uint32List(
      sourceTriangleVertexIndices.length,
    );
    var keptIndexCount = 0;
    for (
      var cornerOffset = 0;
      cornerOffset + 2 < sourceTriangleVertexIndices.length;
      cornerOffset += 3
    ) {
      final firstCluster =
          vertexClusterIndices[sourceTriangleVertexIndices[cornerOffset]];
      final secondCluster =
          vertexClusterIndices[sourceTriangleVertexIndices[cornerOffset + 1]];
      final thirdCluster =
          vertexClusterIndices[sourceTriangleVertexIndices[cornerOffset + 2]];
      final collapsedIntoLineOrPoint =
          firstCluster == secondCluster ||
          secondCluster == thirdCluster ||
          firstCluster == thirdCluster;
      if (collapsedIntoLineOrPoint) continue;
      allKeptTriangleVertexIndices[keptIndexCount++] = firstCluster;
      allKeptTriangleVertexIndices[keptIndexCount++] = secondCluster;
      allKeptTriangleVertexIndices[keptIndexCount++] = thirdCluster;
    }

    final keptTriangleVertexIndices = allKeptTriangleVertexIndices.sublist(
      0,
      keptIndexCount,
    );
    return IndexedTriangleMesh(
      vertexPositions: clusterPositions,
      triangleVertexIndices: keptTriangleVertexIndices,
      vertexColorsRgba: clusterColorsRgba,
      boundingBox: AxisAlignedBoundingBox.enclosingReferencedPositions(
        clusterPositions,
        keptTriangleVertexIndices,
      ),
      originalCenterX: mesh.originalCenterX,
      originalCenterY: mesh.originalCenterY,
      originalCenterZ: mesh.originalCenterZ,
    );
  }
}
