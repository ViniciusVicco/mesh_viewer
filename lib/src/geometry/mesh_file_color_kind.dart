/// Describes the supported color storage used by a mesh file.
enum MeshFileColorKind {
  /// The mesh file has no supported color data.
  none,

  /// The mesh file stores one color for each vertex.
  vertexColors,

  /// The mesh file stores one color for each triangle.
  faceColors,
}
