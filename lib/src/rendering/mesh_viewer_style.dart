import 'dart:ui';

import 'package:mesh_viewer/src/rendering/mesh_color_source.dart';
import 'package:mesh_viewer/src/rendering/mesh_shading_mode.dart';

/// Visual style shared by Canvas and Flutter GPU renderers.
final class MeshViewerStyle {
  /// Creates a mesh style.
  const MeshViewerStyle({
    this.meshColor = const Color(0xFFD9D9D9),
    this.backgroundColor = const Color(0x00000000),
    this.shadingMode = MeshShadingMode.smooth,
    this.colorSource = MeshColorSource.fileColorsWithStyleFallback,
  });

  /// Base color applied to the mesh.
  final Color meshColor;

  /// Background color rendered behind the mesh.
  final Color backgroundColor;

  /// Shading mode used by both renderers.
  final MeshShadingMode shadingMode;

  /// Source used for the mesh base color.
  final MeshColorSource colorSource;

  /// Copies this style with selected values replaced.
  MeshViewerStyle copyWith({
    Color? meshColor,
    Color? backgroundColor,
    MeshShadingMode? shadingMode,
    MeshColorSource? colorSource,
  }) {
    return MeshViewerStyle(
      meshColor: meshColor ?? this.meshColor,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      shadingMode: shadingMode ?? this.shadingMode,
      colorSource: colorSource ?? this.colorSource,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is MeshViewerStyle &&
        other.meshColor == meshColor &&
        other.backgroundColor == backgroundColor &&
        other.shadingMode == shadingMode &&
        other.colorSource == colorSource;
  }

  @override
  int get hashCode =>
      Object.hash(meshColor, backgroundColor, shadingMode, colorSource);
}
