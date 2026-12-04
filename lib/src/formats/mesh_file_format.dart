import 'dart:math';

enum MeshFileFormat {
  stl(fileNameExtension: 'stl'),
  /// PLY polygon mesh format.
  ply(fileNameExtension: 'ply');

  const MeshFileFormat({required this.fileNameExtension});

  final String fileNameExtension;

  static MeshFileFormat? fromFileName(String fileName) {
    final lowercaseExtension = extractLowercaseFileNameExtension(fileName);
    if (lowercaseExtension == null) return null;
    for (final meshFileFormat in MeshFileFormat.values) {
      if (meshFileFormat.fileNameExtension == lowercaseExtension) {
        return meshFileFormat;
      }
    }
    return null;
  }

  static String? extractLowercaseFileNameExtension(String fileName) {
    final lastPathSeparatorIndex = max(
      fileName.lastIndexOf('/'),
      fileName.lastIndexOf('\\'),
    );
    final baseFileName = fileName.substring(lastPathSeparatorIndex + 1);
    final lastDotIndex = baseFileName.lastIndexOf('.');
    final hasNoExtension =
        lastDotIndex <= 0 || lastDotIndex == baseFileName.length - 1;
    if (hasNoExtension) return null;
    return baseFileName.substring(lastDotIndex + 1).toLowerCase();
  }
}
