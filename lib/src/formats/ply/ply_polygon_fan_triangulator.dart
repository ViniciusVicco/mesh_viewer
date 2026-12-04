import 'dart:typed_data';

/// Converts a polygon's ordered corners into a triangle fan.
final class PlyPolygonFanTriangulator {
  /// Creates a polygon fan triangulator.
  const PlyPolygonFanTriangulator();

  /// Returns the number of triangles produced by a polygon with [cornerCount]
  /// corners.
  int triangleCountForPolygon(int cornerCount) {
    return cornerCount < 3 ? 0 : cornerCount - 2;
  }

  /// Appends triangles `(c0, ci, ci + 1)` to [appendTriangle].
  void appendFanTriangles(
    Uint32List polygonCornerIndices,
    int cornerCount,
    void Function(int first, int second, int third) appendTriangle,
  ) {
    if (cornerCount < 3) return;

    final firstCornerIndex = polygonCornerIndices[0];
    for (var cornerIndex = 1; cornerIndex < cornerCount - 1; cornerIndex++) {
      appendTriangle(
        firstCornerIndex,
        polygonCornerIndices[cornerIndex],
        polygonCornerIndices[cornerIndex + 1],
      );
    }
  }
}
