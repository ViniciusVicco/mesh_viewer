import 'package:mesh_viewer/src/camera/orbit_camera_orbit.dart';
import 'package:mesh_viewer/src/commands/mesh_viewer_standard_camera_view.dart';

/// Base type for commands sent to [MeshViewerController].
sealed class MeshViewerCommand {
  /// Creates a mesh viewer command.
  const MeshViewerCommand();
}

enum _CameraRotationDirection { left, right, up, down }

enum _CameraZoomDirection { zoomIn, zoomOut }

/// Rotates the camera by one configured step.
final class RotateCameraByStepCommand extends MeshViewerCommand {
  const RotateCameraByStepCommand._(this._direction);

  /// Rotates left by the configured horizontal step.
  const factory RotateCameraByStepCommand.left() =
      RotateCameraByStepCommand._left;

  /// Rotates right by the configured horizontal step.
  const factory RotateCameraByStepCommand.right() =
      RotateCameraByStepCommand._right;

  /// Rotates upward by the configured vertical step.
  const factory RotateCameraByStepCommand.up() = RotateCameraByStepCommand._up;

  /// Rotates downward by the configured vertical step.
  const factory RotateCameraByStepCommand.down() =
      RotateCameraByStepCommand._down;

  const RotateCameraByStepCommand._left()
    : this._(_CameraRotationDirection.left);
  const RotateCameraByStepCommand._right()
    : this._(_CameraRotationDirection.right);
  const RotateCameraByStepCommand._up() : this._(_CameraRotationDirection.up);
  const RotateCameraByStepCommand._down()
    : this._(_CameraRotationDirection.down);

  final _CameraRotationDirection _direction;

  /// Whether this command rotates left.
  bool get isLeft => _direction == _CameraRotationDirection.left;

  /// Whether this command rotates right.
  bool get isRight => _direction == _CameraRotationDirection.right;

  /// Whether this command rotates upward.
  bool get isUp => _direction == _CameraRotationDirection.up;

  /// Whether this command rotates downward.
  bool get isDown => _direction == _CameraRotationDirection.down;
}

/// Changes camera distance by one configured zoom step.
final class ZoomCameraByStepCommand extends MeshViewerCommand {
  const ZoomCameraByStepCommand._(this._direction);

  /// Moves the camera closer by one step.
  const factory ZoomCameraByStepCommand.zoomIn() = ZoomCameraByStepCommand._in;

  /// Moves the camera farther by one step.
  const factory ZoomCameraByStepCommand.zoomOut() =
      ZoomCameraByStepCommand._out;

  const ZoomCameraByStepCommand._in() : this._(_CameraZoomDirection.zoomIn);
  const ZoomCameraByStepCommand._out() : this._(_CameraZoomDirection.zoomOut);

  final _CameraZoomDirection _direction;

  /// Whether this command zooms in.
  bool get isZoomIn => _direction == _CameraZoomDirection.zoomIn;

  /// Whether this command zooms out.
  bool get isZoomOut => _direction == _CameraZoomDirection.zoomOut;
}

/// Moves the camera to an absolute orbit.
final class SetCameraOrbitCommand extends MeshViewerCommand {
  /// Creates an absolute orbit command.
  const SetCameraOrbitCommand(this.cameraOrbit);

  /// Requested camera orbit.
  final OrbitCameraOrbit cameraOrbit;
}

/// Returns the camera to its configured initial orbit.
final class ResetCameraCommand extends MeshViewerCommand {
  /// Creates a reset command.
  const ResetCameraCommand();
}

/// Moves the camera to a standard view.
final class ShowStandardCameraViewCommand extends MeshViewerCommand {
  /// Creates a standard-view command.
  const ShowStandardCameraViewCommand(this.standardCameraView);

  /// Standard view to show.
  final MeshViewerStandardCameraView standardCameraView;
}

/// Switches the scene between the file's Y axis and Z axis pointing up.
///
/// Sets the override to the opposite of the current effective axis. The
/// override lasts until the source changes or the style's up axis changes.
/// The viewer resets the camera when the effective axis changes.
final class ToggleUpAxisCommand extends MeshViewerCommand {
  /// Creates a toggle-up-axis command.
  const ToggleUpAxisCommand();
}
