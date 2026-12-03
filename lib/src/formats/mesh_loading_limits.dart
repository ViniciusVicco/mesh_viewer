final class MeshLoadingLimits {
  const MeshLoadingLimits({
    this.maximumFileSizeInBytes = defaultMaximumFileSizeInBytes,
    this.maximumTriangleCount = defaultMaximumTriangleCount,
  });

  static const int defaultMaximumFileSizeInBytes = 209715200;
  static const int defaultMaximumTriangleCount = 5000000;

  final int maximumFileSizeInBytes;
  final int maximumTriangleCount;
}
