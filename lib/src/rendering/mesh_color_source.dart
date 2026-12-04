/// Where the mesh base color comes from.
enum MeshColorSource {
  /// Always uses MeshViewerStyle.meshColor.
  styleColor,

  /// Uses colors stored in the file when present, otherwise meshColor.
  fileColorsWithStyleFallback,
}
