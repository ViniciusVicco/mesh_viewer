/// File axis that points up in the scene.
enum MeshUpAxis {
  /// The file's Y axis points up. The mesh is drawn as stored.
  y,

  /// The file's Z axis points up. The scene rotates the mesh -90 degrees
  /// around X so the file's Z axis becomes the scene's Y axis.
  z,

  /// The viewer picks [y] or [z] from the mesh's flat base. Falls back to [y]
  /// when the detection is not confident.
  ///
  /// Only valid in [MeshSceneAnchorStyle.upAxis]. The effective axis of a
  /// loaded mesh is always [y] or [z].
  automatic,
}
