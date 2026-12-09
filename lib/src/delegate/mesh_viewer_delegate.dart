import 'package:mesh_viewer/src/commands/mesh_viewer_command.dart';
import 'package:mesh_viewer/src/controller/mesh_viewer_load_state.dart';
import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';
import 'package:mesh_viewer/src/camera/orbit_camera_orbit.dart';
import 'package:mesh_viewer/src/scene/mesh_up_axis.dart';
import 'package:mesh_viewer/src/scene/mesh_up_axis_detection.dart';

/// Optional callbacks for apps embedding [MeshViewer].
abstract mixin class MeshViewerDelegate {
  /// Called after the first mesh frame is ready.
  void onMeshLoaded(MeshViewerLoadedInformation information) {}

  /// Called once per loaded mesh, just before [onMeshLoaded], with the result
  /// of the up-axis detection.
  ///
  /// The result is [MeshUpAxisDetection.notDetected] when nothing could be
  /// detected. It is reported whatever the style's up axis is.
  void onUpAxisDetected(MeshUpAxisDetection detection) {}

  /// Called after a loaded mesh switches to another up axis. The main trigger
  /// is [ToggleUpAxisCommand]. A change of the style's up axis also triggers it.
  ///
  /// It is not called for the initial load. The initial axis is in
  /// [MeshViewerLoadedInformation.effectiveUpAxis]. [effectiveUpAxis] is always
  /// [MeshUpAxis.y] or [MeshUpAxis.z].
  void onEffectiveUpAxisChanged(MeshUpAxis effectiveUpAxis) {}

  /// Called when loading fails.
  void onMeshViewerFailed(MeshViewerFailure failure) {}

  /// Called after the camera state changes.
  void onCameraOrbitChanged(OrbitCameraOrbit cameraOrbit) {}

  /// Returns false to reject a command.
  bool shouldExecuteMeshViewerCommand(MeshViewerCommand command) => true;

  /// Called after a command changes its target state.
  void onMeshViewerCommandExecuted(MeshViewerCommand command) {}
}
