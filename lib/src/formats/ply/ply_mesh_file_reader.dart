import 'dart:typed_data';

import 'package:mesh_viewer/src/formats/mesh_file_format.dart';
import 'package:mesh_viewer/src/formats/mesh_file_reader.dart';
import 'package:mesh_viewer/src/formats/mesh_loading_limits.dart';
import 'package:mesh_viewer/src/geometry/axis_aligned_bounding_box.dart';
import 'package:mesh_viewer/src/geometry/indexed_triangle_mesh.dart';

import 'ply_header_parser.dart';
import 'ply_mesh_body_reader.dart';

/// Reads indexed triangle meshes from PLY files.
final class PlyMeshFileReader implements MeshFileReader {
  /// Creates a PLY mesh file reader.
  const PlyMeshFileReader();

  @override
  MeshFileFormat get format => MeshFileFormat.ply;

  @override
  bool canReadFileContent(Uint8List fileBytes) {
    return PlyHeaderParser.startsWithPlyMagic(fileBytes);
  }

  @override
  IndexedTriangleMesh readIndexedTriangleMesh(
    Uint8List fileBytes,
    MeshLoadingLimits loadingLimits,
  ) {
    final header = const PlyHeaderParser().parseHeader(fileBytes);
    final bodyContents = const PlyMeshBodyReader().readMeshBody(
      fileBytes,
      header,
      loadingLimits,
    );
    return IndexedTriangleMesh(
      vertexPositions: bodyContents.vertexPositions,
      triangleVertexIndices: bodyContents.triangleVertexIndices,
      vertexNormals: bodyContents.vertexNormals,
      vertexColorsRgba: bodyContents.vertexColorsRgba,
      triangleColorsRgba: bodyContents.triangleColorsRgba,
      boundingBox: AxisAlignedBoundingBox.enclosingReferencedPositions(
        bodyContents.vertexPositions,
        bodyContents.triangleVertexIndices,
      ),
    );
  }
}
