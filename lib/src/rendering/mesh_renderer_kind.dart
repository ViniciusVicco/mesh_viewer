/// Renderer preference selected by the app.
enum MeshRendererPreference {
  /// Selects Flutter GPU when available, then Canvas.
  automatic,

  /// Requires Flutter GPU rendering.
  flutterGpu,

  /// Always uses Canvas rendering.
  canvas,
}

/// Renderer used for a loaded frame.
enum MeshRendererKind {
  /// Flutter GPU rendered the frame.
  flutterGpu,

  /// Canvas rendered the frame.
  canvas,

  /// Canvas rendered after a Flutter GPU failure.
  canvasAfterFlutterGpuFailure,
}
