import 'dart:math';

import 'package:mesh_viewer/src/camera/orbit_camera_framing.dart';
import 'package:mesh_viewer/src/camera/orbit_camera_orbit.dart';
import 'package:vector_math/vector_math_64.dart';

final class OrbitCameraMatrices {
  const OrbitCameraMatrices({
    required this.viewMatrix,
    required this.projectionMatrix,
    required this.viewProjectionMatrix,
    required this.eyePosition,
    required this.orbitDistance,
    required this.nearPlaneDistance,
    required this.farPlaneDistance,
  });

  factory OrbitCameraMatrices.compute({
    required OrbitCameraOrbit orbit,
    required Vector3 targetPosition,
    required double boundingSphereRadius,
    required double viewportAspectRatio,
    OrbitCameraFraming framing = const OrbitCameraFraming(),
  }) {
    final framingDistance = framing.framingDistanceForBoundingSphere(
      boundingSphereRadius: boundingSphereRadius,
      viewportAspectRatio: viewportAspectRatio,
    );
    final orbitDistance = framingDistance * orbit.radiusPercent / 100;
    final thetaRadians = orbit.thetaDegrees * pi / 180;
    final phiRadians = (orbit.phiDegrees * pi / 180).clamp(
      minimumSafePhiRadians,
      pi - minimumSafePhiRadians,
    );
    final eyePosition =
        targetPosition +
        Vector3(
          orbitDistance * sin(phiRadians) * sin(thetaRadians),
          orbitDistance * cos(phiRadians),
          orbitDistance * sin(phiRadians) * cos(thetaRadians),
        );
    final viewMatrix = makeViewMatrix(
      eyePosition,
      targetPosition,
      Vector3(0, 1, 0),
    );
    final targetDistanceFromModelCenter = targetPosition.length;
    final nearPlaneDistance = max(
      orbitDistance -
          1.5 * boundingSphereRadius -
          targetDistanceFromModelCenter,
      0.001 * boundingSphereRadius,
    );
    final farPlaneDistance =
        orbitDistance +
        1.5 * boundingSphereRadius +
        targetDistanceFromModelCenter;
    final projectionMatrix = buildRightHandedZeroToOneDepthPerspectiveMatrix(
      verticalFieldOfViewRadians: framing.verticalFieldOfViewRadians,
      viewportAspectRatio: viewportAspectRatio,
      nearPlaneDistance: nearPlaneDistance,
      farPlaneDistance: farPlaneDistance,
    );
    return OrbitCameraMatrices(
      viewMatrix: viewMatrix,
      projectionMatrix: projectionMatrix,
      viewProjectionMatrix: projectionMatrix * viewMatrix,
      eyePosition: eyePosition,
      orbitDistance: orbitDistance,
      nearPlaneDistance: nearPlaneDistance,
      farPlaneDistance: farPlaneDistance,
    );
  }

  static const double minimumSafePhiRadians = 1e-4;

  final Matrix4 viewMatrix;
  final Matrix4 projectionMatrix;
  final Matrix4 viewProjectionMatrix;
  final Vector3 eyePosition;
  final double orbitDistance;
  final double nearPlaneDistance;
  final double farPlaneDistance;

  static Matrix4 buildRightHandedZeroToOneDepthPerspectiveMatrix({
    required double verticalFieldOfViewRadians,
    required double viewportAspectRatio,
    required double nearPlaneDistance,
    required double farPlaneDistance,
  }) {
    final focalScale = 1 / tan(verticalFieldOfViewRadians / 2);
    final depthRangeInverse = 1 / (nearPlaneDistance - farPlaneDistance);
    return Matrix4.zero()
      ..setEntry(0, 0, focalScale / viewportAspectRatio)
      ..setEntry(1, 1, focalScale)
      ..setEntry(2, 2, farPlaneDistance * depthRangeInverse)
      ..setEntry(2, 3, nearPlaneDistance * farPlaneDistance * depthRangeInverse)
      ..setEntry(3, 2, -1);
  }
}
