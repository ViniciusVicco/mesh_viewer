/// Limits vertical orbit and zoom distance.
final class OrbitCameraLimits {
  /// Creates camera limits.
  const OrbitCameraLimits({
    this.minimumPhiDegrees = 22.5,
    this.maximumPhiDegrees = 157.5,
    this.minimumRadiusPercent = 10,
    this.maximumRadiusPercent = 300,
  });

  /// The smallest vertical orbit angle.
  final double minimumPhiDegrees;

  /// The largest vertical orbit angle.
  final double maximumPhiDegrees;

  /// The nearest camera distance as a percentage.
  final double minimumRadiusPercent;

  /// The farthest camera distance as a percentage.
  final double maximumRadiusPercent;
}
