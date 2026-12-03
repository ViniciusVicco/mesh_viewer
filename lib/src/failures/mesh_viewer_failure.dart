sealed class MeshViewerFailure implements Exception {
  const MeshViewerFailure();

  String get debugDescription;

  @override
  String toString() => debugDescription;
}

final class MeshFileNotFoundFailure extends MeshViewerFailure {
  const MeshFileNotFoundFailure({required this.filePath});

  final String filePath;

  @override
  String get debugDescription =>
      'MeshFileNotFoundFailure: no file at "$filePath".';
}

final class UnsupportedMeshFileFormatFailure extends MeshViewerFailure {
  const UnsupportedMeshFileFormatFailure({required this.fileName});

  final String fileName;

  @override
  String get debugDescription =>
      'UnsupportedMeshFileFormatFailure: "$fileName" is not a supported mesh file.';
}

final class MeshFileTooLargeFailure extends MeshViewerFailure {
  const MeshFileTooLargeFailure({
    required this.fileSizeInBytes,
    required this.maximumFileSizeInBytes,
  });

  final int fileSizeInBytes;
  final int maximumFileSizeInBytes;

  @override
  String get debugDescription =>
      'MeshFileTooLargeFailure: the file has $fileSizeInBytes bytes and the limit is $maximumFileSizeInBytes bytes.';
}

final class MeshTriangleLimitExceededFailure extends MeshViewerFailure {
  const MeshTriangleLimitExceededFailure({
    required this.triangleCount,
    required this.maximumTriangleCount,
  });

  final int triangleCount;
  final int maximumTriangleCount;

  @override
  String get debugDescription =>
      'MeshTriangleLimitExceededFailure: the file has at least $triangleCount triangles and the limit is $maximumTriangleCount.';
}

final class CorruptedMeshFileFailure extends MeshViewerFailure {
  const CorruptedMeshFileFailure({required this.reason});

  final String reason;

  @override
  String get debugDescription => 'CorruptedMeshFileFailure: $reason';
}

final class EmptyMeshFileFailure extends MeshViewerFailure {
  const EmptyMeshFileFailure();

  @override
  String get debugDescription =>
      'EmptyMeshFileFailure: the file has no visible triangle.';
}

final class FlutterGpuRendererUnavailableFailure extends MeshViewerFailure {
  const FlutterGpuRendererUnavailableFailure({required this.reason});

  final String reason;

  @override
  String get debugDescription =>
      'FlutterGpuRendererUnavailableFailure: $reason';
}
