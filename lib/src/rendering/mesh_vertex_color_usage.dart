import 'package:mesh_viewer/src/rendering/mesh_color_source.dart';
import 'package:mesh_viewer/src/rendering/mesh_viewer_style.dart';

abstract final class MeshVertexColorUsage {
  static bool shouldUseFileVertexColors(
    MeshViewerStyle style, {
    required bool meshHasVertexColors,
  }) {
    return style.colorSource == MeshColorSource.fileColorsWithStyleFallback &&
        meshHasVertexColors;
  }
}
