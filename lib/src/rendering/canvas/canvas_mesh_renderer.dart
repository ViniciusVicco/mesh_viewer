import 'dart:ui' as ui;

import 'package:mesh_viewer/src/geometry/indexed_triangle_mesh.dart';
import 'package:mesh_viewer/src/rendering/canvas/depth_sorted_triangle_batch_builder.dart';
import 'package:mesh_viewer/src/rendering/mesh_frame_parameters.dart';
import 'package:mesh_viewer/src/rendering/mesh_renderer.dart';
import 'package:mesh_viewer/src/rendering/mesh_renderer_kind.dart';
import 'package:mesh_viewer/src/rendering/mesh_vertex_color_usage.dart';

final class CanvasMeshRenderer implements MeshRenderer {
  CanvasMeshRenderer({
    required IndexedTriangleMesh mesh,
    this.kind = MeshRendererKind.canvas,
  }) : mesh = mesh,
       depthSortedTriangleBatchBuilder = DepthSortedTriangleBatchBuilder(
         mesh: mesh,
       ),
       renderedTriangleCount = mesh.triangleCount;

  @override
  final MeshRendererKind kind;

  @override
  final int renderedTriangleCount;

  final IndexedTriangleMesh mesh;
  final DepthSortedTriangleBatchBuilder depthSortedTriangleBatchBuilder;

  @override
  void paintMeshFrame(ui.Canvas canvas, MeshFrameParameters frameParameters) {
    final logicalViewportSize = frameParameters.logicalViewportSize;
    final style = frameParameters.style;
    if (style.backgroundColor.a > 0) {
      canvas.drawRect(
        ui.Offset.zero & logicalViewportSize,
        ui.Paint()..color = style.backgroundColor,
      );
    }
    final depthSortedTriangleBatch = depthSortedTriangleBatchBuilder.buildBatch(
      cameraMatrices: frameParameters.cameraMatrices,
      logicalViewportWidth: logicalViewportSize.width,
      logicalViewportHeight: logicalViewportSize.height,
      meshColorArgb: style.meshColor.toARGB32(),
      shadingMode: style.shadingMode,
      useFileVertexColors: MeshVertexColorUsage.shouldUseFileVertexColors(
        style,
        meshHasVertexColors: mesh.hasVertexColors,
      ),
    );
    if (depthSortedTriangleBatch.triangleCount == 0) return;
    final triangleVertices = ui.Vertices.raw(
      ui.VertexMode.triangles,
      depthSortedTriangleBatch.logicalScreenPositions,
      colors: depthSortedTriangleBatch.cornerColorsArgb,
    );
    canvas.drawVertices(triangleVertices, ui.BlendMode.dst, ui.Paint());
    triangleVertices.dispose();
  }

  @override
  Future<ui.Image?> renderMeshFrameToImage(
    MeshFrameParameters frameParameters,
  ) async {
    final logicalViewportSize = frameParameters.logicalViewportSize;
    if (logicalViewportSize.isEmpty) return null;
    final pictureRecorder = ui.PictureRecorder();
    final pictureCanvas = ui.Canvas(pictureRecorder);
    pictureCanvas.scale(
      frameParameters.physicalRenderWidth / logicalViewportSize.width,
      frameParameters.physicalRenderHeight / logicalViewportSize.height,
    );
    paintMeshFrame(pictureCanvas, frameParameters);
    final picture = pictureRecorder.endRecording();
    final image = await picture.toImage(
      frameParameters.physicalRenderWidth,
      frameParameters.physicalRenderHeight,
    );
    picture.dispose();
    return image;
  }

  @override
  void dispose() {}
}
