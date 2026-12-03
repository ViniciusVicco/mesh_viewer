import 'dart:typed_data';

import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';
import 'package:mesh_viewer/src/formats/mesh_file_format.dart';
import 'package:mesh_viewer/src/formats/mesh_file_reader.dart';
import 'package:mesh_viewer/src/formats/mesh_loading_limits.dart';
import 'package:mesh_viewer/src/formats/stl/ascii_stl_triangle_soup_reader.dart';
import 'package:mesh_viewer/src/formats/stl/binary_stl_triangle_soup_reader.dart';
import 'package:mesh_viewer/src/formats/stl/stl_encoding_detector.dart';
import 'package:mesh_viewer/src/geometry/indexed_triangle_mesh.dart';
import 'package:mesh_viewer/src/geometry/spatial_hash_vertex_welder.dart';
import 'package:mesh_viewer/src/geometry/triangle_soup.dart';

final class StlMeshFileReader implements MeshFileReader {
  const StlMeshFileReader();

  @override
  MeshFileFormat get format => MeshFileFormat.stl;

  @override
  bool canReadFileContent(Uint8List fileBytes) {
    return const StlEncodingDetector().looksLikeStlContent(fileBytes);
  }

  @override
  IndexedTriangleMesh readIndexedTriangleMesh(
    Uint8List fileBytes,
    MeshLoadingLimits loadingLimits,
  ) {
    final encodingDetection = const StlEncodingDetector().detectEncoding(
      fileBytes,
    );
    final TriangleSoup triangleSoup;
    switch (encodingDetection.encoding) {
      case StlEncoding.binary:
        if (encodingDetection.binaryTriangleCount >
            loadingLimits.maximumTriangleCount) {
          throw MeshTriangleLimitExceededFailure(
            triangleCount: encodingDetection.binaryTriangleCount,
            maximumTriangleCount: loadingLimits.maximumTriangleCount,
          );
        }
        triangleSoup = const BinaryStlTriangleSoupReader().readTriangleSoup(
          fileBytes,
          triangleCount: encodingDetection.binaryTriangleCount,
        );
      case StlEncoding.ascii:
        triangleSoup = const AsciiStlTriangleSoupReader().readTriangleSoup(
          fileBytes,
          maximumTriangleCount: loadingLimits.maximumTriangleCount,
        );
    }
    if (triangleSoup.triangleCount == 0) {
      throw const EmptyMeshFileFailure();
    }
    return const SpatialHashVertexWelder().weldTriangleSoup(triangleSoup);
  }
}
