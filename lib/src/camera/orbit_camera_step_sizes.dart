final class OrbitCameraStepSizes {
  const OrbitCameraStepSizes({
    this.thetaStepDegrees = 5,
    this.phiStepDegrees = 5,
    this.radiusStepPercent = 10,
  });

  final double thetaStepDegrees;
  final double phiStepDegrees;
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
