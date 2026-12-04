/// Step sizes used by relative camera commands.
final class OrbitCameraStepSizes {
  /// Creates camera step sizes.
  const OrbitCameraStepSizes({
    this.thetaStepDegrees = 5,
    this.phiStepDegrees = 5,
    this.radiusStepPercent = 10,
  });

  /// Horizontal rotation step in degrees.
  final double thetaStepDegrees;

  /// Vertical rotation step in degrees.
  final double phiStepDegrees;

  /// Zoom step as a percentage.
  final double radiusStepPercent;

  @override
  bool operator ==(Object other) {
    return other is OrbitCameraStepSizes &&
        other.thetaStepDegrees == thetaStepDegrees &&
        other.phiStepDegrees == phiStepDegrees &&
        other.radiusStepPercent == radiusStepPercent;
  }

  @override
  int get hashCode =>
      Object.hash(thetaStepDegrees, phiStepDegrees, radiusStepPercent);
}
