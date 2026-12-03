import 'dart:typed_data';

import 'package:mesh_viewer/src/formats/mesh_file_format.dart';
import 'package:mesh_viewer/src/formats/mesh_loading_limits.dart';
import 'package:mesh_viewer/src/geometry/indexed_triangle_mesh.dart';

abstract interface class MeshFileReader {
  MeshFileFormat get format;

  bool canReadFileContent(Uint8List fileBytes);

  IndexedTriangleMesh readIndexedTriangleMesh(
    Uint8List fileBytes,
    MeshLoadingLimits loadingLimits,
  );
}
