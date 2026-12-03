import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:mesh_viewer/src/camera/orbit_camera_orbit.dart';
import 'package:mesh_viewer/src/controller/mesh_viewer_controller.dart';

final class OrbitCameraTransition {
  OrbitCameraTransition({
    required TickerProvider tickerProvider,
    required this.controller,
    this.readCameraTargetCenter = _defaultCameraTargetCenter,
  }) {
    transitionTicker = tickerProvider.createTicker(_handleTransitionTick);
  }

  static const double orbitCompletionThresholdDegrees = 0.01;
  static const double radiusCompletionThresholdPercent = 0.01;
  static const double targetCompletionThreshold = 0.000001;

  static ({double x, double y, double z}) _defaultCameraTargetCenter() =>
      (x: 0.0, y: 0.0, z: 0.0);

  final MeshViewerController controller;
  final ({double x, double y, double z}) Function() readCameraTargetCenter;
  late final Ticker transitionTicker;
  Duration? previousElapsed;

  bool get isActive => transitionTicker.isActive;

  void start() {
    if (controller.cameraTransitionDecayDuration == Duration.zero) {
      controller.applyCameraTransitionFrame(
        controller.goalCameraOrbit,
        controller.goalCameraTargetInFileCoordinates,
      );
      stop(preserveCurrentState: false);
      return;
    }
    previousElapsed = null;
    if (!transitionTicker.isActive) transitionTicker.start();
  }

  void stop({required bool preserveCurrentState}) {
    if (transitionTicker.isActive) transitionTicker.stop();
    previousElapsed = null;
    if (preserveCurrentState) {
      controller.preserveCurrentCameraStateAsGoal();
    }
  }

  void _handleTransitionTick(Duration elapsed) {
    final elapsedSincePreviousTick = previousElapsed == null
        ? (elapsed == Duration.zero
              ? const Duration(milliseconds: 16)
              : elapsed)
        : elapsed - previousElapsed!;
    previousElapsed = elapsed;
    final decayDuration = controller.cameraTransitionDecayDuration;
    final interpolationFactor = decayDuration == Duration.zero
        ? 1.0
        : 1 -
              math.exp(
                -elapsedSincePreviousTick.inMicroseconds /
                    decayDuration.inMicroseconds,
              );
    final currentOrbit = controller.cameraOrbit;
    final goalOrbit = controller.goalCameraOrbit;
    final nextOrbit = currentOrbit.copyWith(
      thetaDegrees: _approach(
        currentOrbit.thetaDegrees,
        goalOrbit.thetaDegrees,
        interpolationFactor,
      ),
      phiDegrees: _approach(
        currentOrbit.phiDegrees,
        goalOrbit.phiDegrees,
        interpolationFactor,
      ),
      radiusPercent: _approach(
        currentOrbit.radiusPercent,
        goalOrbit.radiusPercent,
        interpolationFactor,
      ),
    );
    final nextTarget = _approachTarget(
      controller.cameraTargetInFileCoordinates,
      controller.goalCameraTargetInFileCoordinates,
      interpolationFactor,
    );
    final hasReachedGoal =
        _hasReachedOrbitGoal(nextOrbit, goalOrbit) &&
        _hasReachedTargetGoal(
          nextTarget,
          controller.goalCameraTargetInFileCoordinates,
        );
    controller.applyCameraTransitionFrame(
      hasReachedGoal ? goalOrbit : nextOrbit,
      hasReachedGoal
          ? controller.goalCameraTargetInFileCoordinates
          : nextTarget,
    );
    if (hasReachedGoal) stop(preserveCurrentState: false);
  }

  bool _hasReachedOrbitGoal(
    OrbitCameraOrbit currentOrbit,
    OrbitCameraOrbit goalOrbit,
  ) {
    return (currentOrbit.thetaDegrees - goalOrbit.thetaDegrees).abs() <
            orbitCompletionThresholdDegrees &&
        (currentOrbit.phiDegrees - goalOrbit.phiDegrees).abs() <
            orbitCompletionThresholdDegrees &&
        (currentOrbit.radiusPercent - goalOrbit.radiusPercent).abs() <
            radiusCompletionThresholdPercent;
  }

  bool _hasReachedTargetGoal(
    ({double x, double y, double z})? currentTarget,
    ({double x, double y, double z})? goalTarget,
  ) {
    final currentEffectiveTarget = currentTarget ?? readCameraTargetCenter();
    final goalEffectiveTarget = goalTarget ?? readCameraTargetCenter();
    return (currentEffectiveTarget.x - goalEffectiveTarget.x).abs() <
            targetCompletionThreshold &&
        (currentEffectiveTarget.y - goalEffectiveTarget.y).abs() <
            targetCompletionThreshold &&
        (currentEffectiveTarget.z - goalEffectiveTarget.z).abs() <
            targetCompletionThreshold;
  }

  ({double x, double y, double z}) _approachTarget(
    ({double x, double y, double z})? currentTarget,
    ({double x, double y, double z})? goalTarget,
    double interpolationFactor,
  ) {
    final currentEffectiveTarget = currentTarget ?? readCameraTargetCenter();
    final goalEffectiveTarget = goalTarget ?? readCameraTargetCenter();
    return (
      x: _approach(
        currentEffectiveTarget.x,
        goalEffectiveTarget.x,
        interpolationFactor,
      ),
      y: _approach(
        currentEffectiveTarget.y,
        goalEffectiveTarget.y,
        interpolationFactor,
      ),
      z: _approach(
        currentEffectiveTarget.z,
        goalEffectiveTarget.z,
        interpolationFactor,
      ),
    );
  }

  double _approach(double current, double goal, double factor) {
    return current + (goal - current) * factor;
  }

  void dispose() {
    stop(preserveCurrentState: false);
    transitionTicker.dispose();
  }
}
