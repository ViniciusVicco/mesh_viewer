import 'package:mesh_viewer/src/camera/orbit_camera_limits.dart';

/// An orbit camera position in degrees and distance percent.
final class OrbitCameraOrbit {
  /// Creates an orbit camera position.
  const OrbitCameraOrbit({
    required this.thetaDegrees,
    required this.phiDegrees,
    required this.radiusPercent,
  });

  /// The default orbit used by model-viewer style cameras.
  static const OrbitCameraOrbit modelViewerDefaultOrbit = OrbitCameraOrbit(
    thetaDegrees: 0,
    phiDegrees: 75,
    radiusPercent: 105,
  );

  /// Horizontal orbit angle in degrees.
  final double thetaDegrees;

  /// Vertical orbit angle in degrees.
  final double phiDegrees;

  /// Camera distance as a percentage of the framed distance.
  final double radiusPercent;

  /// Returns this orbit constrained by [cameraLimits].
  OrbitCameraOrbit clampedToLimits(OrbitCameraLimits cameraLimits) {
    return OrbitCameraOrbit(
      thetaDegrees: thetaDegrees,
      phiDegrees: phiDegrees
          .clamp(cameraLimits.minimumPhiDegrees, cameraLimits.maximumPhiDegrees)
          .toDouble(),
      radiusPercent: radiusPercent
          .clamp(
            cameraLimits.minimumRadiusPercent,
            cameraLimits.maximumRadiusPercent,
          )
          .toDouble(),
    );
  }

  /// Copies this orbit with selected values replaced.
  OrbitCameraOrbit copyWith({
    double? thetaDegrees,
    double? phiDegrees,
    double? radiusPercent,
  }) {
    return OrbitCameraOrbit(
      thetaDegrees: thetaDegrees ?? this.thetaDegrees,
      phiDegrees: phiDegrees ?? this.phiDegrees,
      radiusPercent: radiusPercent ?? this.radiusPercent,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is OrbitCameraOrbit &&
        other.thetaDegrees == thetaDegrees &&
        other.phiDegrees == phiDegrees &&
        other.radiusPercent == radiusPercent;
  }

  @override
  int get hashCode => Object.hash(thetaDegrees, phiDegrees, radiusPercent);

  @override
  String toString() {
    return 'OrbitCameraOrbit(theta: $thetaDegrees°, phi: $phiDegrees°, radius: $radiusPercent%)';
  }
}
