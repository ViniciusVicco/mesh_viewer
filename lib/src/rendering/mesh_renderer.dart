import 'dart:ui' as ui;

import 'package:mesh_viewer/src/rendering/mesh_frame_parameters.dart';
import 'package:mesh_viewer/src/rendering/mesh_renderer_kind.dart';

abstract interface class MeshRenderer {
  MeshRendererKind get kind;

  int get renderedTriangleCount;

  void paintMeshFrame(ui.Canvas canvas, MeshFrameParameters frameParameters);

  Future<ui.Image?> renderMeshFrameToImage(MeshFrameParameters frameParameters);

  void dispose();
}
