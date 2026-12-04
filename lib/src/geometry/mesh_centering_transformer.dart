import 'dart:typed_data';

import 'package:mesh_viewer/src/geometry/axis_aligned_bounding_box.dart';
import 'package:mesh_viewer/src/geometry/indexed_triangle_mesh.dart';

final class MeshCenteringTransformer {
  const MeshCenteringTransformer();

  IndexedTriangleMesh centerMeshAtOrigin(IndexedTriangleMesh mesh) {
    final boundingBox = mesh.boundingBox;
    final centerX = boundingBox.centerX;
    final centerY = boundingBox.centerY;
    final centerZ = boundingBox.centerZ;
    final vertexPositions = mesh.vertexPositions;
    final centeredVertexPositions = Float32List(vertexPositions.length);
    for (
      var positionOffset = 0;
      positionOffset + 2 < vertexPositions.length;
      positionOffset += 3
    ) {
      centeredVertexPositions[positionOffset] =
          vertexPositions[positionOffset] - centerX;
      centeredVertexPositions[positionOffset + 1] =
          vertexPositions[positionOffset + 1] - centerY;
      centeredVertexPositions[positionOffset + 2] =
          vertexPositions[positionOffset + 2] - centerZ;
    }
    return mesh.copyWith(
      vertexPositions: centeredVertexPositions,
      boundingBox: AxisAlignedBoundingBox.enclosingReferencedPositions(
        centeredVertexPositions,
        mesh.triangleVertexIndices,
      ),
      originalCenterX: mesh.originalCenterX + centerX,
      originalCenterY: mesh.originalCenterY + centerY,
      originalCenterZ: mesh.originalCenterZ + centerZ,
    );
  }
}
