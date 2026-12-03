import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';
import 'package:mesh_viewer/src/geometry/axis_aligned_bounding_box.dart';
import 'package:mesh_viewer/src/rendering/mesh_renderer_kind.dart';

sealed class MeshViewerLoadState {
  const MeshViewerLoadState();
}

final class MeshViewerIdleState extends MeshViewerLoadState {
  const MeshViewerIdleState();
}

final class MeshViewerLoadingState extends MeshViewerLoadState {
  const MeshViewerLoadingState();
}

final class MeshViewerLoadedState extends MeshViewerLoadState {
  const MeshViewerLoadedState({required this.information});

  final MeshViewerLoadedInformation information;
}

final class MeshViewerFailedState extends MeshViewerLoadState {
  const MeshViewerFailedState({required this.failure});

  final MeshViewerFailure failure;
}

final class MeshViewerLoadedInformation {
  const MeshViewerLoadedInformation({
    required this.sourceTriangleCount,
    required this.renderedTriangleCount,
    required this.vertexCount,
    required this.rendererKind,
    required this.loadDuration,
    required this.originalBoundingBox,
  });

  final int sourceTriangleCount;
  final int renderedTriangleCount;
  final int vertexCount;
  final MeshRendererKind rendererKind;
  final Duration loadDuration;
  final AxisAlignedBoundingBox originalBoundingBox;
}
