import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';
import 'package:mesh_viewer/src/geometry/indexed_triangle_mesh.dart';
import 'package:mesh_viewer/src/geometry/mesh_file_color_kind.dart';
import 'package:mesh_viewer/src/scene/mesh_up_axis_detection.dart';

sealed class MeshLoadingResult {
  const MeshLoadingResult();
}

final class MeshLoadingSuccess extends MeshLoadingResult {
  const MeshLoadingSuccess({
    required this.mesh,
    required this.sourceTriangleCount,
    required this.fileColorKind,
    required this.upAxisDetection,
    required this.processingDuration,
  });

  final IndexedTriangleMesh mesh;
  final int sourceTriangleCount;

  /// The color storage kind reported by the source mesh file.
  final MeshFileColorKind fileColorKind;

  /// Up-axis guess computed from the mesh in file space.
  final MeshUpAxisDetection upAxisDetection;

  final Duration processingDuration;
}

final class MeshLoadingFailed extends MeshLoadingResult {
  const MeshLoadingFailed({required this.failure});

  final MeshViewerFailure failure;
}
