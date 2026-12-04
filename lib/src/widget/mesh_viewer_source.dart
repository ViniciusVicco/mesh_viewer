import 'dart:typed_data';

/// Source data supplied to [MeshViewer].
sealed class MeshViewerSource {
  const MeshViewerSource();

  /// Creates a source loaded from a local path or file URI.
  const factory MeshViewerSource.filePath(String filePath) =
      MeshViewerFilePathSource;

  /// Creates a source loaded from in-memory bytes.
  const factory MeshViewerSource.fileBytes(
    Uint8List fileBytes, {
    required String fileName,
  }) = MeshViewerFileBytesSource;
}

/// Mesh source backed by a path supplied by the app.
final class MeshViewerFilePathSource extends MeshViewerSource {
  /// Creates a path-backed mesh source.
  const MeshViewerFilePathSource(this.filePath);

  static final RegExp fileSchemePrefixPattern = RegExp(r'^file:(//)?');

  /// Path or file URI supplied by the app.
  final String filePath;

  /// Returns the path without a supported `file:` scheme.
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

/// Mesh source backed by bytes supplied by the app.
final class MeshViewerFileBytesSource extends MeshViewerSource {
  /// Creates a byte-backed mesh source.
  const MeshViewerFileBytesSource(this.fileBytes, {required this.fileName});

  /// STL or future mesh format bytes.
  final Uint8List fileBytes;

  /// Name used to resolve the source format.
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
