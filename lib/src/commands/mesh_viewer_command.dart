import 'package:mesh_viewer/src/camera/orbit_camera_orbit.dart';
import 'package:mesh_viewer/src/commands/mesh_viewer_standard_camera_view.dart';

sealed class MeshViewerCommand {
  const MeshViewerCommand();
}

enum _CameraRotationDirection { left, right, up, down }

enum _CameraZoomDirection { zoomIn, zoomOut }

final class RotateCameraByStepCommand extends MeshViewerCommand {
  const RotateCameraByStepCommand._(this._direction);

  const factory RotateCameraByStepCommand.left() =
      RotateCameraByStepCommand._left;

  const factory RotateCameraByStepCommand.right() =
      RotateCameraByStepCommand._right;

  const factory RotateCameraByStepCommand.up() = RotateCameraByStepCommand._up;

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

  bool get isLeft => _direction == _CameraRotationDirection.left;

  bool get isRight => _direction == _CameraRotationDirection.right;

  bool get isUp => _direction == _CameraRotationDirection.up;

  bool get isDown => _direction == _CameraRotationDirection.down;
}

final class ZoomCameraByStepCommand extends MeshViewerCommand {
  const ZoomCameraByStepCommand._(this._direction);

  const factory ZoomCameraByStepCommand.zoomIn() = ZoomCameraByStepCommand._in;

  const factory ZoomCameraByStepCommand.zoomOut() =
      ZoomCameraByStepCommand._out;

  const ZoomCameraByStepCommand._in() : this._(_CameraZoomDirection.zoomIn);
  const ZoomCameraByStepCommand._out() : this._(_CameraZoomDirection.zoomOut);

  final _CameraZoomDirection _direction;

  bool get isZoomIn => _direction == _CameraZoomDirection.zoomIn;

  bool get isZoomOut => _direction == _CameraZoomDirection.zoomOut;
}

final class SetCameraOrbitCommand extends MeshViewerCommand {
  const SetCameraOrbitCommand(this.cameraOrbit);

  final OrbitCameraOrbit cameraOrbit;
}

final class ResetCameraCommand extends MeshViewerCommand {
  const ResetCameraCommand();
}

final class ShowStandardCameraViewCommand extends MeshViewerCommand {
  const ShowStandardCameraViewCommand(this.standardCameraView);

  final MeshViewerStandardCameraView standardCameraView;
}
