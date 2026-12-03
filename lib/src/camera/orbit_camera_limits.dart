final class OrbitCameraLimits {
  const OrbitCameraLimits({
    this.minimumPhiDegrees = 22.5,
    this.maximumPhiDegrees = 157.5,
    this.minimumRadiusPercent = 10,
    this.maximumRadiusPercent = 300,
  });

  final double minimumPhiDegrees;
  final double maximumPhiDegrees;
  final double minimumRadiusPercent;
  final double maximumRadiusPercent;
}
