import 'dart:math';
import 'dart:typed_data';

import 'package:mesh_viewer/src/camera/orbit_camera_matrices.dart';
import 'package:mesh_viewer/src/geometry/indexed_triangle_mesh.dart';
import 'package:mesh_viewer/src/rendering/mesh_lighting_model.dart';
import 'package:mesh_viewer/src/rendering/mesh_shading_mode.dart';

final class DepthSortedTriangleBatch {
  const DepthSortedTriangleBatch({
    required this.logicalScreenPositions,
    required this.cornerColorsArgb,
    required this.sourceTriangleIndicesInDrawOrder,
    required this.triangleCount,
  });

  final Float32List logicalScreenPositions;
  final Int32List cornerColorsArgb;
  final Int32List sourceTriangleIndicesInDrawOrder;
  final int triangleCount;
}

final class DepthSortedTriangleBatchBuilder {
  DepthSortedTriangleBatchBuilder({required this.mesh})
    : vertexScreenX = Float32List(mesh.vertexCount),
      vertexScreenY = Float32List(mesh.vertexCount),
      vertexViewX = Float32List(mesh.vertexCount),
      vertexViewY = Float32List(mesh.vertexCount),
      vertexViewZ = Float32List(mesh.vertexCount),
      vertexColorsArgb = Int32List(mesh.vertexCount),
      triangleFlatColorsArgb = Int32List(mesh.triangleCount),
      triangleFacingAmounts = Float32List(mesh.triangleCount),
      candidateTriangleIndices = Int32List(mesh.triangleCount),
      candidateFarFirstDistanceKeys = Uint16List(mesh.triangleCount),
      sortedTriangleIndices = Int32List(mesh.triangleCount),
      distanceKeyBucketOffsets = Int32List(distanceKeyBucketCount),
      outputLogicalScreenPositions = Float32List(mesh.triangleCount * 6),
      outputCornerColorsArgb = Int32List(mesh.triangleCount * 3);

  static const int distanceKeyBucketCount = 65536;
  static const int largestDistanceKey = distanceKeyBucketCount - 1;

  final IndexedTriangleMesh mesh;
  final Float32List vertexScreenX;
  final Float32List vertexScreenY;
  final Float32List vertexViewX;
  final Float32List vertexViewY;
  final Float32List vertexViewZ;
  final Int32List vertexColorsArgb;
  final Int32List triangleFlatColorsArgb;
  final Float32List triangleFacingAmounts;
  final Int32List candidateTriangleIndices;
  final Uint16List candidateFarFirstDistanceKeys;
  final Int32List sortedTriangleIndices;
  final Int32List distanceKeyBucketOffsets;
  final Float32List outputLogicalScreenPositions;
  final Int32List outputCornerColorsArgb;

  double baseRedChannel = 0;
  double baseGreenChannel = 0;
  double baseBlueChannel = 0;
  int baseAlphaBits = 0xFF000000;

  DepthSortedTriangleBatch buildBatch({
    required OrbitCameraMatrices cameraMatrices,
    required double logicalViewportWidth,
    required double logicalViewportHeight,
    required int meshColorArgb,
    required MeshShadingMode shadingMode,
    required bool useFileVertexColors,
  }) {
    baseRedChannel = ((meshColorArgb >> 16) & 0xFF) / 255;
    baseGreenChannel = ((meshColorArgb >> 8) & 0xFF) / 255;
    baseBlueChannel = (meshColorArgb & 0xFF) / 255;
    baseAlphaBits = ((meshColorArgb >> 24) & 0xFF) << 24;

    final view = cameraMatrices.viewMatrix.storage;
    final m00 = view[0], m10 = view[1], m20 = view[2];
    final m01 = view[4], m11 = view[5], m21 = view[6];
    final m02 = view[8], m12 = view[9], m22 = view[10];
    final m03 = view[12], m13 = view[13], m23 = view[14];
    final projection = cameraMatrices.projectionMatrix.storage;
    final projectionScaleX = projection[0];
    final projectionScaleY = projection[5];
    final halfViewportWidth = logicalViewportWidth / 2;
    final halfViewportHeight = logicalViewportHeight / 2;
    final nearPlaneDistance = cameraMatrices.nearPlaneDistance;

    final vertexPositions = mesh.vertexPositions;
    final vertexNormals = mesh.vertexNormals;
    final fileVertexColorsRgba = useFileVertexColors
        ? mesh.vertexColorsRgba!
        : null;
    final useSmoothShading =
        shadingMode == MeshShadingMode.smooth && vertexNormals != null;
    final vertexCount = mesh.vertexCount;

    var minimumViewDistance = double.infinity;
    var maximumViewDistance = double.negativeInfinity;
    for (
      var vertexIndex = 0, positionOffset = 0;
      vertexIndex < vertexCount;
      vertexIndex++, positionOffset += 3
    ) {
      final x = vertexPositions[positionOffset];
      final y = vertexPositions[positionOffset + 1];
      final z = vertexPositions[positionOffset + 2];
      final viewX = m00 * x + m01 * y + m02 * z + m03;
      final viewY = m10 * x + m11 * y + m12 * z + m13;
      final viewZ = m20 * x + m21 * y + m22 * z + m23;
      vertexViewX[vertexIndex] = viewX;
      vertexViewY[vertexIndex] = viewY;
      vertexViewZ[vertexIndex] = viewZ;
      final viewDistance = -viewZ;
      if (viewDistance > nearPlaneDistance) {
        final inverseViewDistance = 1 / viewDistance;
        vertexScreenX[vertexIndex] =
            halfViewportWidth +
            viewX * projectionScaleX * inverseViewDistance * halfViewportWidth;
        vertexScreenY[vertexIndex] =
            halfViewportHeight -
            viewY * projectionScaleY * inverseViewDistance * halfViewportHeight;
        if (viewDistance < minimumViewDistance) {
          minimumViewDistance = viewDistance;
        }
        if (viewDistance > maximumViewDistance) {
          maximumViewDistance = viewDistance;
        }
      }
      if (useSmoothShading) {
        final normalX = vertexNormals[positionOffset];
        final normalY = vertexNormals[positionOffset + 1];
        final normalZ = vertexNormals[positionOffset + 2];
        final viewNormalX = m00 * normalX + m01 * normalY + m02 * normalZ;
        final viewNormalY = m10 * normalX + m11 * normalY + m12 * normalZ;
        final viewNormalZ = m20 * normalX + m21 * normalY + m22 * normalZ;
        final viewLength = sqrt(viewX * viewX + viewY * viewY + viewZ * viewZ);
        final normalDotDirectionToEye = viewLength > 0
            ? -(viewNormalX * viewX +
                      viewNormalY * viewY +
                      viewNormalZ * viewZ) /
                  viewLength
            : 1.0;
        final vertexColorOffset =
            vertexIndex * IndexedTriangleMesh.colorChannelCount;
        final vertexRed = fileVertexColorsRgba == null
            ? baseRedChannel
            : fileVertexColorsRgba[vertexColorOffset] / 255;
        final vertexGreen = fileVertexColorsRgba == null
            ? baseGreenChannel
            : fileVertexColorsRgba[vertexColorOffset + 1] / 255;
        final vertexBlue = fileVertexColorsRgba == null
            ? baseBlueChannel
            : fileVertexColorsRgba[vertexColorOffset + 2] / 255;
        vertexColorsArgb[vertexIndex] = packLitColorArgb(
          normalDotDirectionToEye.abs(),
          vertexRed,
          vertexGreen,
          vertexBlue,
        );
      }
    }

    final triangleVertexIndices = mesh.triangleVertexIndices;
    final triangleCount = mesh.triangleCount;
    final viewDistanceRange = maximumViewDistance - minimumViewDistance;
    final distanceKeyScale = viewDistanceRange > 0
        ? largestDistanceKey / viewDistanceRange
        : 0.0;
    distanceKeyBucketOffsets.fillRange(0, distanceKeyBucketCount, 0);
    var candidateCount = 0;

    for (
      var triangleIndex = 0;
      triangleIndex < triangleCount;
      triangleIndex++
    ) {
      final cornerOffset = triangleIndex * 3;
      final firstVertex = triangleVertexIndices[cornerOffset];
      final secondVertex = triangleVertexIndices[cornerOffset + 1];
      final thirdVertex = triangleVertexIndices[cornerOffset + 2];
      final firstDistance = -vertexViewZ[firstVertex];
      final secondDistance = -vertexViewZ[secondVertex];
      final thirdDistance = -vertexViewZ[thirdVertex];
      final hasCornerTooCloseToCamera =
          firstDistance <= nearPlaneDistance ||
          secondDistance <= nearPlaneDistance ||
          thirdDistance <= nearPlaneDistance;
      if (hasCornerTooCloseToCamera) continue;

      final averageDistance =
          (firstDistance + secondDistance + thirdDistance) / 3;
      final nearFirstKey =
          ((averageDistance - minimumViewDistance) * distanceKeyScale)
              .toInt()
              .clamp(0, largestDistanceKey);
      final farFirstKey = largestDistanceKey - nearFirstKey;
      candidateTriangleIndices[candidateCount] = triangleIndex;
      candidateFarFirstDistanceKeys[candidateCount] = farFirstKey;
      distanceKeyBucketOffsets[farFirstKey]++;
      candidateCount++;

      if (!useSmoothShading) {
        final facingAmount = faceFacingAmount(
          firstVertex,
          secondVertex,
          thirdVertex,
        );
        triangleFacingAmounts[triangleIndex] = facingAmount;
        if (fileVertexColorsRgba == null) {
          triangleFlatColorsArgb[triangleIndex] = packLitColorArgb(
            facingAmount,
            baseRedChannel,
            baseGreenChannel,
            baseBlueChannel,
          );
        }
      }
    }

    var runningOffset = 0;
    for (
      var bucketIndex = 0;
      bucketIndex < distanceKeyBucketCount;
      bucketIndex++
    ) {
      final bucketSize = distanceKeyBucketOffsets[bucketIndex];
      distanceKeyBucketOffsets[bucketIndex] = runningOffset;
      runningOffset += bucketSize;
    }
    for (
      var candidateIndex = 0;
      candidateIndex < candidateCount;
      candidateIndex++
    ) {
      final bucketIndex = candidateFarFirstDistanceKeys[candidateIndex];
      sortedTriangleIndices[distanceKeyBucketOffsets[bucketIndex]++] =
          candidateTriangleIndices[candidateIndex];
    }

    var positionWriteOffset = 0;
    var colorWriteOffset = 0;
    for (var drawIndex = 0; drawIndex < candidateCount; drawIndex++) {
      final triangleIndex = sortedTriangleIndices[drawIndex];
      final cornerOffset = triangleIndex * 3;
      for (var cornerIndex = 0; cornerIndex < 3; cornerIndex++) {
        final vertexIndex = triangleVertexIndices[cornerOffset + cornerIndex];
        outputLogicalScreenPositions[positionWriteOffset++] =
            vertexScreenX[vertexIndex];
        outputLogicalScreenPositions[positionWriteOffset++] =
            vertexScreenY[vertexIndex];
        if (useSmoothShading) {
          outputCornerColorsArgb[colorWriteOffset++] =
              vertexColorsArgb[vertexIndex];
        } else if (fileVertexColorsRgba == null) {
          outputCornerColorsArgb[colorWriteOffset++] =
              triangleFlatColorsArgb[triangleIndex];
        } else {
          final vertexColorOffset =
              vertexIndex * IndexedTriangleMesh.colorChannelCount;
          outputCornerColorsArgb[colorWriteOffset++] = packLitColorArgb(
            triangleFacingAmounts[triangleIndex],
            fileVertexColorsRgba[vertexColorOffset] / 255,
            fileVertexColorsRgba[vertexColorOffset + 1] / 255,
            fileVertexColorsRgba[vertexColorOffset + 2] / 255,
          );
        }
      }
    }

    return DepthSortedTriangleBatch(
      logicalScreenPositions: Float32List.sublistView(
        outputLogicalScreenPositions,
        0,
        positionWriteOffset,
      ),
      cornerColorsArgb: Int32List.sublistView(
        outputCornerColorsArgb,
        0,
        colorWriteOffset,
      ),
      sourceTriangleIndicesInDrawOrder: Int32List.sublistView(
        sortedTriangleIndices,
        0,
        candidateCount,
      ),
      triangleCount: candidateCount,
    );
  }

  double faceFacingAmount(int firstVertex, int secondVertex, int thirdVertex) {
    final firstX = vertexViewX[firstVertex];
    final firstY = vertexViewY[firstVertex];
    final firstZ = vertexViewZ[firstVertex];
    final firstEdgeX = vertexViewX[secondVertex] - firstX;
    final firstEdgeY = vertexViewY[secondVertex] - firstY;
    final firstEdgeZ = vertexViewZ[secondVertex] - firstZ;
    final secondEdgeX = vertexViewX[thirdVertex] - firstX;
    final secondEdgeY = vertexViewY[thirdVertex] - firstY;
    final secondEdgeZ = vertexViewZ[thirdVertex] - firstZ;
    final faceNormalX = firstEdgeY * secondEdgeZ - firstEdgeZ * secondEdgeY;
    final faceNormalY = firstEdgeZ * secondEdgeX - firstEdgeX * secondEdgeZ;
    final faceNormalZ = firstEdgeX * secondEdgeY - firstEdgeY * secondEdgeX;
    final centerX =
        (firstX + vertexViewX[secondVertex] + vertexViewX[thirdVertex]) / 3;
    final centerY =
        (firstY + vertexViewY[secondVertex] + vertexViewY[thirdVertex]) / 3;
    final centerZ =
        (firstZ + vertexViewZ[secondVertex] + vertexViewZ[thirdVertex]) / 3;
    final lengthProduct = sqrt(
      (faceNormalX * faceNormalX +
              faceNormalY * faceNormalY +
              faceNormalZ * faceNormalZ) *
          (centerX * centerX + centerY * centerY + centerZ * centerZ),
    );
    if (lengthProduct == 0) return 1;
    return ((faceNormalX * centerX +
                faceNormalY * centerY +
                faceNormalZ * centerZ) /
            lengthProduct)
        .abs();
  }

  int packLitColorArgb(
    double facingAmount,
    double red,
    double green,
    double blue,
  ) {
    final diffuseFactor = MeshLightingModel.diffuseLightFactor(facingAmount);
    final specularTerm = MeshLightingModel.specularLightTerm(facingAmount);
    final packedRed = convertChannelToByte(red * diffuseFactor + specularTerm);
    final packedGreen = convertChannelToByte(
      green * diffuseFactor + specularTerm,
    );
    final packedBlue = convertChannelToByte(
      blue * diffuseFactor + specularTerm,
    );
    return baseAlphaBits | (packedRed << 16) | (packedGreen << 8) | packedBlue;
  }

  static int convertChannelToByte(double channel) {
    if (channel <= 0) return 0;
    if (channel >= 1) return 255;
    return (channel * 255).round();
  }
}
