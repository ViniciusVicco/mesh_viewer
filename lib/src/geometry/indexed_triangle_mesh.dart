import 'dart:typed_data';

import 'package:mesh_viewer/src/geometry/axis_aligned_bounding_box.dart';

final class IndexedTriangleMesh {
  IndexedTriangleMesh({
    required this.vertexPositions,
    required this.triangleVertexIndices,
    required this.boundingBox,
    this.vertexNormals,
    this.originalCenterX = 0,
    this.originalCenterY = 0,
    this.originalCenterZ = 0,
  });

  final Float32List vertexPositions;
  final Uint32List triangleVertexIndices;
  final Float32List? vertexNormals;
  final AxisAlignedBoundingBox boundingBox;
  final double originalCenterX;
  final double originalCenterY;
  final double originalCenterZ;

  int get vertexCount => vertexPositions.length ~/ 3;

  int get triangleCount => triangleVertexIndices.length ~/ 3;

  AxisAlignedBoundingBox get originalBoundingBox => boundingBox.translatedBy(
    originalCenterX,
    originalCenterY,
    originalCenterZ,
  );

  IndexedTriangleMesh copyWithVertexNormals(Float32List vertexNormals) {
    return IndexedTriangleMesh(
      vertexPositions: vertexPositions,
      triangleVertexIndices: triangleVertexIndices,
      boundingBox: boundingBox,
      vertexNormals: vertexNormals,
      originalCenterX: originalCenterX,
      originalCenterY: originalCenterY,
      originalCenterZ: originalCenterZ,
    );
  }
}
