import 'package:mesh_viewer/src/commands/mesh_viewer_command.dart';
import 'package:mesh_viewer/src/controller/mesh_viewer_load_state.dart';
import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';
import 'package:mesh_viewer/src/camera/orbit_camera_orbit.dart';

/// Optional callbacks for apps embedding [MeshViewer].
abstract mixin class MeshViewerDelegate {
  /// Called after the first mesh frame is ready.
  void onMeshLoaded(MeshViewerLoadedInformation information) {}

  /// Called when loading fails.
  void onMeshViewerFailed(MeshViewerFailure failure) {}

  /// Called after the camera state changes.
  void onCameraOrbitChanged(OrbitCameraOrbit cameraOrbit) {}

  /// Returns false to reject a command.
  bool shouldExecuteMeshViewerCommand(MeshViewerCommand command) => true;

  /// Called after a command changes its target state.
  void onMeshViewerCommandExecuted(MeshViewerCommand command) {}
}
