import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';
import 'package:mesh_viewer/src/geometry/axis_aligned_bounding_box.dart';
import 'package:mesh_viewer/src/geometry/mesh_file_color_kind.dart';
import 'package:mesh_viewer/src/rendering/mesh_renderer_kind.dart';
import 'package:mesh_viewer/src/scene/mesh_up_axis.dart';
import 'package:mesh_viewer/src/scene/mesh_up_axis_detection.dart';

/// Current loading state of a [MeshViewer].
sealed class MeshViewerLoadState {
  const MeshViewerLoadState();
}

/// State before a source starts loading.
final class MeshViewerIdleState extends MeshViewerLoadState {
  /// Creates an idle state.
  const MeshViewerIdleState();
}

/// State while a mesh source is being loaded.
final class MeshViewerLoadingState extends MeshViewerLoadState {
  /// Creates a loading state.
  const MeshViewerLoadingState();
}

/// State after a mesh has rendered its first frame.
final class MeshViewerLoadedState extends MeshViewerLoadState {
  /// Creates a loaded state with [information].
  const MeshViewerLoadedState({required this.information});

  /// Details about the loaded mesh.
  final MeshViewerLoadedInformation information;
}

/// State after a mesh fails to load or render.
final class MeshViewerFailedState extends MeshViewerLoadState {
  /// Creates a failed state with [failure].
  const MeshViewerFailedState({required this.failure});

  /// Failure explaining the load problem.
  final MeshViewerFailure failure;
}

/// Metrics describing a successfully loaded mesh.
final class MeshViewerLoadedInformation {
  /// Creates loaded-mesh information.
  const MeshViewerLoadedInformation({
    required this.sourceTriangleCount,
    required this.renderedTriangleCount,
    required this.vertexCount,
    required this.rendererKind,
    required this.loadDuration,
    required this.originalBoundingBox,
    this.fileColorKind = MeshFileColorKind.none,
    this.upAxisDetection = MeshUpAxisDetection.notDetected,
    this.effectiveUpAxis = MeshUpAxis.y,
  });

  /// Triangle count in the source file.
  final int sourceTriangleCount;

  /// Triangle count sent to the active renderer.
  final int renderedTriangleCount;

  /// Number of vertices sent to the active renderer.
  final int vertexCount;

  /// Renderer used for the first loaded frame.
  final MeshRendererKind rendererKind;

  /// Time spent loading and preparing the first frame.
  final Duration loadDuration;

  /// Bounds measured in the original file coordinates.
  final AxisAlignedBoundingBox originalBoundingBox;

  /// Color storage detected in the source file.
  final MeshFileColorKind fileColorKind;

  /// Result of the up-axis detection on the loaded mesh.
  final MeshUpAxisDetection upAxisDetection;

  /// File axis drawn as up when the first frame was ready. Always
  /// [MeshUpAxis.y] or [MeshUpAxis.z].
  final MeshUpAxis effectiveUpAxis;
}
