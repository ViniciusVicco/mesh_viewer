import 'dart:ui';

import 'package:mesh_viewer/src/rendering/mesh_shading_mode.dart';

final class MeshViewerStyle {
  const MeshViewerStyle({
    this.meshColor = const Color(0xFFD9D9D9),
    this.backgroundColor = const Color(0x00000000),
    this.shadingMode = MeshShadingMode.smooth,
  });

  final Color meshColor;
  final Color backgroundColor;
  final MeshShadingMode shadingMode;

  MeshViewerStyle copyWith({
    Color? meshColor,
    Color? backgroundColor,
    MeshShadingMode? shadingMode,
  }) {
    return MeshViewerStyle(
      meshColor: meshColor ?? this.meshColor,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      shadingMode: shadingMode ?? this.shadingMode,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is MeshViewerStyle &&
        other.meshColor == meshColor &&
        other.backgroundColor == backgroundColor &&
        other.shadingMode == shadingMode;
  }

  @override
  int get hashCode => Object.hash(meshColor, backgroundColor, shadingMode);
}
