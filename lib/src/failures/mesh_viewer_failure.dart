/// Base exception for mesh loading and rendering failures.
sealed class MeshViewerFailure implements Exception {
  /// Creates a mesh viewer failure.
  const MeshViewerFailure();

  /// A readable description suitable for logs or app error mapping.
  String get debugDescription;

  @override
  String toString() => debugDescription;
}

/// Indicates that the requested mesh file does not exist.
final class MeshFileNotFoundFailure extends MeshViewerFailure {
  /// Creates a missing-file failure.
  const MeshFileNotFoundFailure({required this.filePath});

  /// The path that could not be opened.
  final String filePath;

  @override
  String get debugDescription =>
      'MeshFileNotFoundFailure: no file at "$filePath".';
}

/// Indicates that the source extension is unsupported.
final class UnsupportedMeshFileFormatFailure extends MeshViewerFailure {
  /// Creates an unsupported-format failure.
  const UnsupportedMeshFileFormatFailure({required this.fileName});

  /// The source name that has no reader.
  final String fileName;

  @override
  String get debugDescription =>
      'UnsupportedMeshFileFormatFailure: "$fileName" is not a supported mesh file.';
}

/// Indicates that the source exceeds the configured byte limit.
final class MeshFileTooLargeFailure extends MeshViewerFailure {
  /// Creates a file-size-limit failure.
  const MeshFileTooLargeFailure({
    required this.fileSizeInBytes,
    required this.maximumFileSizeInBytes,
  });

  /// Actual source size in bytes.
  final int fileSizeInBytes;

  /// Maximum accepted source size in bytes.
  final int maximumFileSizeInBytes;

  @override
  String get debugDescription =>
      'MeshFileTooLargeFailure: the file has $fileSizeInBytes bytes and the limit is $maximumFileSizeInBytes bytes.';
}

/// Indicates that the source exceeds the configured triangle limit.
final class MeshTriangleLimitExceededFailure extends MeshViewerFailure {
  /// Creates a triangle-limit failure.
  const MeshTriangleLimitExceededFailure({
    required this.triangleCount,
    required this.maximumTriangleCount,
  });

  /// Triangle count found or reached during parsing.
  final int triangleCount;

  /// Maximum accepted triangle count.
  final int maximumTriangleCount;

  @override
  String get debugDescription =>
      'MeshTriangleLimitExceededFailure: the file has at least $triangleCount triangles and the limit is $maximumTriangleCount.';
}

/// Indicates that the mesh bytes could not be parsed.
final class CorruptedMeshFileFailure extends MeshViewerFailure {
  /// Creates a corrupted-file failure.
  const CorruptedMeshFileFailure({required this.reason});

  /// Parser or renderer reason for the failure.
  final String reason;

  @override
  String get debugDescription => 'CorruptedMeshFileFailure: $reason';
}

/// Indicates that the source contains no visible triangles.
final class EmptyMeshFileFailure extends MeshViewerFailure {
  /// Creates an empty-file failure.
  const EmptyMeshFileFailure();

  @override
  String get debugDescription =>
      'EmptyMeshFileFailure: the file has no visible triangle.';
}

/// Indicates that a requested Flutter GPU renderer is unavailable.
final class FlutterGpuRendererUnavailableFailure extends MeshViewerFailure {
  /// Creates a GPU-unavailable failure.
  const FlutterGpuRendererUnavailableFailure({required this.reason});

  /// Runtime reason for GPU renderer failure.
  final String reason;

  @override
  String get debugDescription =>
      'FlutterGpuRendererUnavailableFailure: $reason';
}
