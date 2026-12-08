import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:mesh_viewer/src/camera/orbit_camera_framing.dart';
import 'package:mesh_viewer/src/camera/orbit_camera_matrices.dart';
import 'package:mesh_viewer/src/controller/mesh_viewer_controller.dart';
import 'package:mesh_viewer/src/interaction/orbit_camera_inertia_simulation.dart';

final class OrbitCameraGestureController {
  OrbitCameraGestureController({
    required this.meshViewerController,
    required TickerProvider tickerProvider,
    required this.readViewportLogicalSize,
    required this.readCurrentCameraMatrices,
    required this.readDefaultCameraTargetInFileCoordinates,
    this.constrainPannedCameraTargetInFileCoordinates,
    this.onGestureStart,
    this.onGestureFirstUpdate,
    this.onCameraInteractionSettled,
  }) {
    inertiaTicker = tickerProvider.createTicker(handleInertiaTick);
  }

  static const double orbitDegreesPerViewportShortestSide = 180;
  static const double minimumInertiaStartSpeedDegreesPerSecond = 20;

  final MeshViewerController meshViewerController;
  final Size Function() readViewportLogicalSize;
  final OrbitCameraMatrices? Function() readCurrentCameraMatrices;
  final ({double x, double y, double z}) Function()
  readDefaultCameraTargetInFileCoordinates;

  /// Adjusts a panned target before it is applied, for example to keep the
  /// camera above the ground.
  final ({double x, double y, double z}) Function(
    ({double x, double y, double z}) pannedCameraTarget,
  )?
  constrainPannedCameraTargetInFileCoordinates;
  final VoidCallback? onGestureStart;

  /// Called on the first scale update of each gesture, so a plain tap does not
  /// count as camera movement.
  final VoidCallback? onGestureFirstUpdate;

  /// Called when a gesture ends without inertia, or when inertia stops.
  final VoidCallback? onCameraInteractionSettled;

  late final Ticker inertiaTicker;
  OrbitCameraInertiaSimulation? activeInertiaSimulation;
  Duration? previousInertiaTickElapsed;
  double previousGestureScale = 1;
  int previousGesturePointerCount = 0;
  bool lastGestureUpdateWasSingleFingerOrbit = false;
  bool hasGestureReceivedUpdate = false;

  double get orbitDegreesPerLogicalPixel {
    final viewportLogicalSize = readViewportLogicalSize();
    final viewportShortestSide = min(
      viewportLogicalSize.width,
      viewportLogicalSize.height,
    );
    if (viewportShortestSide <= 0) return 0;
    return orbitDegreesPerViewportShortestSide / viewportShortestSide;
  }

  void handleScaleStart(ScaleStartDetails details) {
    stopInertia();
    onGestureStart?.call();
    hasGestureReceivedUpdate = false;
    previousGestureScale = 1;
    previousGesturePointerCount = details.pointerCount;
    lastGestureUpdateWasSingleFingerOrbit = false;
  }

  void handleScaleUpdate(ScaleUpdateDetails details) {
    if (!hasGestureReceivedUpdate) {
      hasGestureReceivedUpdate = true;
      onGestureFirstUpdate?.call();
    }
    if (details.pointerCount != previousGesturePointerCount) {
      previousGestureScale = details.scale;
      previousGesturePointerCount = details.pointerCount;
    }
    if (details.pointerCount <= 1) {
      orbitByLogicalPixelDelta(details.focalPointDelta);
      lastGestureUpdateWasSingleFingerOrbit = true;
      return;
    }
    lastGestureUpdateWasSingleFingerOrbit = false;
    panByLogicalPixelDelta(details.focalPointDelta);
    final scaleIncrement = previousGestureScale > 0
        ? details.scale / previousGestureScale
        : 1.0;
    previousGestureScale = details.scale;
    if (scaleIncrement > 0 && scaleIncrement != 1) {
      zoomByScaleIncrement(scaleIncrement);
    }
  }

  void handleScaleEnd(ScaleEndDetails details) {
    if (!lastGestureUpdateWasSingleFingerOrbit) {
      onCameraInteractionSettled?.call();
      return;
    }
    final releaseVelocity = details.velocity.pixelsPerSecond;
    final degreesPerLogicalPixel = orbitDegreesPerLogicalPixel;
    final thetaVelocityDegreesPerSecond =
        -releaseVelocity.dx * degreesPerLogicalPixel;
    final phiVelocityDegreesPerSecond =
        -releaseVelocity.dy * degreesPerLogicalPixel;
    final releaseSpeed = sqrt(
      thetaVelocityDegreesPerSecond * thetaVelocityDegreesPerSecond +
          phiVelocityDegreesPerSecond * phiVelocityDegreesPerSecond,
    );
    if (releaseSpeed < minimumInertiaStartSpeedDegreesPerSecond) {
      onCameraInteractionSettled?.call();
      return;
    }
    activeInertiaSimulation = OrbitCameraInertiaSimulation(
      initialThetaVelocityDegreesPerSecond: thetaVelocityDegreesPerSecond,
      initialPhiVelocityDegreesPerSecond: phiVelocityDegreesPerSecond,
    );
    previousInertiaTickElapsed = null;
    if (!inertiaTicker.isActive) inertiaTicker.start();
  }

  void orbitByLogicalPixelDelta(Offset logicalPixelDelta) {
    final degreesPerLogicalPixel = orbitDegreesPerLogicalPixel;
    final cameraOrbit = meshViewerController.cameraOrbit;
    meshViewerController.setCameraOrbit(
      cameraOrbit.thetaDegrees - logicalPixelDelta.dx * degreesPerLogicalPixel,
      cameraOrbit.phiDegrees - logicalPixelDelta.dy * degreesPerLogicalPixel,
      cameraOrbit.radiusPercent,
    );
  }

  void panByLogicalPixelDelta(Offset logicalPixelDelta) {
    final cameraMatrices = readCurrentCameraMatrices();
    final viewportLogicalSize = readViewportLogicalSize();
    if (cameraMatrices == null || viewportLogicalSize.height <= 0) return;
    final modelUnitsPerLogicalPixel =
        2 *
        cameraMatrices.orbitDistance *
        tan(const OrbitCameraFraming().verticalFieldOfViewRadians / 2) /
        viewportLogicalSize.height;
    final viewMatrix = cameraMatrices.viewMatrix;
    final rightX = viewMatrix.entry(0, 0);
    final rightY = viewMatrix.entry(0, 1);
    final rightZ = viewMatrix.entry(0, 2);
    final upX = viewMatrix.entry(1, 0);
    final upY = viewMatrix.entry(1, 1);
    final upZ = viewMatrix.entry(1, 2);
    final rightAmount = -logicalPixelDelta.dx * modelUnitsPerLogicalPixel;
    final upAmount = logicalPixelDelta.dy * modelUnitsPerLogicalPixel;
    final currentTarget =
        meshViewerController.cameraTargetInFileCoordinates ??
        readDefaultCameraTargetInFileCoordinates();
    final pannedTarget = (
      x: currentTarget.x + rightX * rightAmount + upX * upAmount,
      y: currentTarget.y + rightY * rightAmount + upY * upAmount,
      z: currentTarget.z + rightZ * rightAmount + upZ * upAmount,
    );
    final constrainedTarget =
        constrainPannedCameraTargetInFileCoordinates?.call(pannedTarget) ??
        pannedTarget;
    meshViewerController.setCameraTarget(
      constrainedTarget.x,
      constrainedTarget.y,
      constrainedTarget.z,
    );
  }

  void zoomByScaleIncrement(double scaleIncrement) {
    final cameraOrbit = meshViewerController.cameraOrbit;
    meshViewerController.setCameraOrbit(
      cameraOrbit.thetaDegrees,
      cameraOrbit.phiDegrees,
      cameraOrbit.radiusPercent / scaleIncrement,
    );
  }

  void handleInertiaTick(Duration elapsed) {
    final inertiaSimulation = activeInertiaSimulation;
    if (inertiaSimulation == null) {
      stopInertia();
      return;
    }
    final previousElapsed = previousInertiaTickElapsed ?? elapsed;
    previousInertiaTickElapsed = elapsed;
    final orbitDelta = inertiaSimulation.advanceBy(elapsed - previousElapsed);
    final cameraOrbit = meshViewerController.cameraOrbit;
    meshViewerController.setCameraOrbit(
      cameraOrbit.thetaDegrees + orbitDelta.thetaDeltaDegrees,
      cameraOrbit.phiDegrees + orbitDelta.phiDeltaDegrees,
      cameraOrbit.radiusPercent,
    );
    if (inertiaSimulation.hasStopped) stopInertia();
  }

  void stopInertia() {
    final inertiaWasActive = activeInertiaSimulation != null;
    activeInertiaSimulation = null;
    if (inertiaTicker.isActive) inertiaTicker.stop();
    if (inertiaWasActive) onCameraInteractionSettled?.call();
  }

  void dispose() {
    stopInertia();
    inertiaTicker.dispose();
  }
}
