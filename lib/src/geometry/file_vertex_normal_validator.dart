import 'dart:math';
import 'dart:typed_data';

/// Validates and normalizes file-provided vertex normals.
final class FileVertexNormalValidator {
  /// Creates a file vertex normal validator.
  const FileVertexNormalValidator();

  /// Returns normalized normals only when every source normal is usable.
  Float32List? normalizeWhenEveryNormalIsValid(
    Float32List? vertexNormals, {
    required int vertexCount,
  }) {
    if (vertexNormals == null || vertexNormals.length != vertexCount * 3) {
      return null;
    }

    final normalizedVertexNormals = Float32List(vertexNormals.length);
    for (
      var normalOffset = 0;
      normalOffset < vertexNormals.length;
      normalOffset += 3
    ) {
      final normalX = vertexNormals[normalOffset];
      final normalY = vertexNormals[normalOffset + 1];
      final normalZ = vertexNormals[normalOffset + 2];
      if (!normalX.isFinite || !normalY.isFinite || !normalZ.isFinite) {
        return null;
      }

      final largestComponent = max(
        max(normalX.abs(), normalY.abs()),
        normalZ.abs(),
      );
      if (largestComponent == 0) return null;

      final scaledX = normalX / largestComponent;
      final scaledY = normalY / largestComponent;
      final scaledZ = normalZ / largestComponent;
      final scaledLength = sqrt(
        scaledX * scaledX + scaledY * scaledY + scaledZ * scaledZ,
      );
      normalizedVertexNormals[normalOffset] = scaledX / scaledLength;
      normalizedVertexNormals[normalOffset + 1] = scaledY / scaledLength;
      normalizedVertexNormals[normalOffset + 2] = scaledZ / scaledLength;
    }
    return normalizedVertexNormals;
  }
}
