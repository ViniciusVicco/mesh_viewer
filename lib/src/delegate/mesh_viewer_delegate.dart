import 'package:mesh_viewer/src/commands/mesh_viewer_command.dart';
import 'package:mesh_viewer/src/controller/mesh_viewer_load_state.dart';
import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';
import 'package:mesh_viewer/src/camera/orbit_camera_orbit.dart';

abstract mixin class MeshViewerDelegate {
  void onMeshLoaded(MeshViewerLoadedInformation information) {}

  void onMeshViewerFailed(MeshViewerFailure failure) {}

  void onCameraOrbitChanged(OrbitCameraOrbit cameraOrbit) {}

  bool shouldExecuteMeshViewerCommand(MeshViewerCommand command) => true;

  void onMeshViewerCommandExecuted(MeshViewerCommand command) {}
}
