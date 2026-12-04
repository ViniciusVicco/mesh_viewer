/// Surface shading mode used by mesh renderers.
enum MeshShadingMode {
  /// Interpolates normals across triangle vertices.
  smooth,

  /// Uses one normal for each triangle.
  flat,
}
