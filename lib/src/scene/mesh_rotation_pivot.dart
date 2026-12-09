/// Point of the mesh around which the camera orbits.
enum MeshRotationPivot {
  /// The center of the mesh bounding box.
  center,

  /// The center of the bounding box base, at the lowest height along the up
  /// axis.
  bottomCenter,
}
