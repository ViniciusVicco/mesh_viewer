import 'dart:typed_data';

import 'package:mesh_viewer/src/geometry/indexed_triangle_mesh.dart';

/// Expands per-triangle colors into per-vertex colors by copying vertices.
final class FaceColorVertexSplitter {
  /// Creates a face-color vertex splitter.
  const FaceColorVertexSplitter();

  /// Splits vertices wherever adjacent triangles have different colors.
  IndexedTriangleMesh splitVerticesByTriangleColor(IndexedTriangleMesh mesh) {
    final triangleColorsRgba = mesh.triangleColorsRgba;
    if (triangleColorsRgba == null) return mesh;

    final vertexCount = mesh.vertexCount;
    final firstCopyOfVertex = Int32List(vertexCount)
      ..fillRange(0, vertexCount, -1);
    var copyCapacity = vertexCount == 0 ? 1 : vertexCount;
    var nextCopy = Int32List(copyCapacity);
    var copySourceVertex = Int32List(copyCapacity);
    var copyPackedColor = Uint32List(copyCapacity);
    final sourceTriangleVertexIndices = mesh.triangleVertexIndices;
    final newTriangleVertexIndices = Uint32List(
      sourceTriangleVertexIndices.length,
    );
    var copyCount = 0;

    for (
      var cornerIndex = 0;
      cornerIndex < sourceTriangleVertexIndices.length;
      cornerIndex++
    ) {
      final triangleIndex = cornerIndex ~/ 3;
      final sourceVertex = sourceTriangleVertexIndices[cornerIndex];
      final triangleColorOffset =
          triangleIndex * IndexedTriangleMesh.colorChannelCount;
      final packedColor =
          (triangleColorsRgba[triangleColorOffset] << 24) |
          (triangleColorsRgba[triangleColorOffset + 1] << 16) |
          (triangleColorsRgba[triangleColorOffset + 2] << 8) |
          triangleColorsRgba[triangleColorOffset + 3];

      var copyIndex = firstCopyOfVertex[sourceVertex];
      while (copyIndex != -1 && copyPackedColor[copyIndex] != packedColor) {
        copyIndex = nextCopy[copyIndex];
      }
      if (copyIndex == -1) {
        if (copyCount == copyCapacity) {
          copyCapacity *= 2;
          nextCopy = _growInt32List(nextCopy, copyCapacity);
          copySourceVertex = _growInt32List(copySourceVertex, copyCapacity);
          copyPackedColor = _growUint32List(copyPackedColor, copyCapacity);
        }
        copyIndex = copyCount++;
        copySourceVertex[copyIndex] = sourceVertex;
        copyPackedColor[copyIndex] = packedColor;
        nextCopy[copyIndex] = firstCopyOfVertex[sourceVertex];
        firstCopyOfVertex[sourceVertex] = copyIndex;
      }
      newTriangleVertexIndices[cornerIndex] = copyIndex;
    }

    final copiedVertexPositions = Float32List(copyCount * 3);
    final sourceVertexNormals = mesh.vertexNormals;
    final copiedVertexNormals = sourceVertexNormals == null
        ? null
        : Float32List(copyCount * 3);
    final copiedVertexColorsRgba = Uint8List(
      copyCount * IndexedTriangleMesh.colorChannelCount,
    );
    for (var copyIndex = 0; copyIndex < copyCount; copyIndex++) {
      final sourceVertexOffset = copySourceVertex[copyIndex] * 3;
      final copiedVertexOffset = copyIndex * 3;
      copiedVertexPositions.setRange(
        copiedVertexOffset,
        copiedVertexOffset + 3,
        mesh.vertexPositions,
        sourceVertexOffset,
      );
      if (copiedVertexNormals != null) {
        copiedVertexNormals.setRange(
          copiedVertexOffset,
          copiedVertexOffset + 3,
          sourceVertexNormals!,
          sourceVertexOffset,
        );
      }
      final packedColor = copyPackedColor[copyIndex];
      final copiedColorOffset =
          copyIndex * IndexedTriangleMesh.colorChannelCount;
      copiedVertexColorsRgba[copiedColorOffset] = packedColor >> 24;
      copiedVertexColorsRgba[copiedColorOffset + 1] = packedColor >> 16;
      copiedVertexColorsRgba[copiedColorOffset + 2] = packedColor >> 8;
      copiedVertexColorsRgba[copiedColorOffset + 3] = packedColor;
    }

    return mesh.copyWith(
      vertexPositions: copiedVertexPositions,
      triangleVertexIndices: newTriangleVertexIndices,
      vertexNormals: copiedVertexNormals,
      vertexColorsRgba: copiedVertexColorsRgba,
      removeTriangleColors: true,
    );
  }

  static Int32List _growInt32List(Int32List source, int newLength) {
    return Int32List(newLength)..setRange(0, source.length, source);
  }

  static Uint32List _growUint32List(Uint32List source, int newLength) {
    return Uint32List(newLength)..setRange(0, source.length, source);
  }
}
