import 'dart:typed_data';

sealed class MeshViewerSource {
  const MeshViewerSource();

  const factory MeshViewerSource.filePath(String filePath) =
      MeshViewerFilePathSource;

  const factory MeshViewerSource.fileBytes(
    Uint8List fileBytes, {
    required String fileName,
  }) = MeshViewerFileBytesSource;
}

final class MeshViewerFilePathSource extends MeshViewerSource {
  const MeshViewerFilePathSource(this.filePath);

  static final RegExp fileSchemePrefixPattern = RegExp(r'^file:(//)?');

  final String filePath;

  String get filePathWithoutFileScheme {
    if (!filePath.startsWith('file:')) return filePath;
    final literalPathWithoutFileScheme = filePath.replaceFirst(
      fileSchemePrefixPattern,
      '',
    );
    final parsedFileUri = Uri.tryParse(filePath);
    final uriCannotRepresentThePath =
        parsedFileUri == null ||
        parsedFileUri.hasQuery ||
        parsedFileUri.hasFragment;
    if (uriCannotRepresentThePath) return literalPathWithoutFileScheme;
    try {
      return parsedFileUri.toFilePath();
    } catch (_) {
      return literalPathWithoutFileScheme;
    }
  }

  @override
  bool operator ==(Object other) {
    return other is MeshViewerFilePathSource && other.filePath == filePath;
  }

  @override
  int get hashCode => filePath.hashCode;
}

final class MeshViewerFileBytesSource extends MeshViewerSource {
  const MeshViewerFileBytesSource(this.fileBytes, {required this.fileName});

  final Uint8List fileBytes;
  final String fileName;

  @override
  bool operator ==(Object other) {
    return other is MeshViewerFileBytesSource &&
        identical(other.fileBytes, fileBytes) &&
        other.fileName == fileName;
  }

  @override
  int get hashCode => Object.hash(identityHashCode(fileBytes), fileName);
}
