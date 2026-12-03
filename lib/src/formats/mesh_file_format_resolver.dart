import 'dart:typed_data';

import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';
import 'package:mesh_viewer/src/formats/mesh_file_format.dart';
import 'package:mesh_viewer/src/formats/mesh_file_reader.dart';

final class MeshFileFormatResolver {
  const MeshFileFormatResolver({required this.meshFileReaders});

  final List<MeshFileReader> meshFileReaders;

  MeshFileReader resolveMeshFileReader({
    required String fileName,
    required Uint8List fileBytes,
  }) {
    final lowercaseExtension = MeshFileFormat.extractLowercaseFileNameExtension(
      fileName,
    );
    if (lowercaseExtension != null) {
      final meshFileFormat = MeshFileFormat.fromFileName(fileName);
      if (meshFileFormat != null) {
        for (final meshFileReader in meshFileReaders) {
          if (meshFileReader.format == meshFileFormat) return meshFileReader;
        }
      }
      throw UnsupportedMeshFileFormatFailure(fileName: fileName);
    }
    for (final meshFileReader in meshFileReaders) {
      if (meshFileReader.canReadFileContent(fileBytes)) return meshFileReader;
    }
    throw UnsupportedMeshFileFormatFailure(fileName: fileName);
  }
}
