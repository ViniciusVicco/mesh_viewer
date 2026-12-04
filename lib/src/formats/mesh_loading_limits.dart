/// Safety limits applied while loading a mesh source.
final class MeshLoadingLimits {
  /// Creates loading limits.
  const MeshLoadingLimits({
    this.maximumFileSizeInBytes = defaultMaximumFileSizeInBytes,
    this.maximumTriangleCount = defaultMaximumTriangleCount,
  });

  /// Default maximum source size: 200 MB.
  static const int defaultMaximumFileSizeInBytes = 209715200;

  /// Default maximum source triangle count.
  static const int defaultMaximumTriangleCount = 5000000;

  /// Maximum accepted source size in bytes.
  final int maximumFileSizeInBytes;

  /// Maximum accepted source triangle count.
  final int maximumTriangleCount;
}
