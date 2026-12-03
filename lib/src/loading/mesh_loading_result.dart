import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';
import 'package:mesh_viewer/src/geometry/indexed_triangle_mesh.dart';

sealed class MeshLoadingResult {
  const MeshLoadingResult();
}

final class MeshLoadingSuccess extends MeshLoadingResult {
  const MeshLoadingSuccess({
    required this.mesh,
    required this.sourceTriangleCount,
    required this.processingDuration,
  });

  final IndexedTriangleMesh mesh;
  final int sourceTriangleCount;
  final Duration processingDuration;
}

final class MeshLoadingFailed extends MeshLoadingResult {
  const MeshLoadingFailed({required this.failure});

  final MeshViewerFailure failure;
}
