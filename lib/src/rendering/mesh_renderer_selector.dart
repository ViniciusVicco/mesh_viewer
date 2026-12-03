import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';
import 'package:mesh_viewer/src/geometry/indexed_triangle_mesh.dart';
import 'package:mesh_viewer/src/rendering/canvas/canvas_mesh_renderer.dart';
import 'package:mesh_viewer/src/rendering/flutter_gpu/flutter_gpu_availability_probe.dart';
import 'package:mesh_viewer/src/rendering/flutter_gpu/flutter_gpu_mesh_renderer.dart';
import 'package:mesh_viewer/src/rendering/flutter_gpu/flutter_gpu_shader_library_loader.dart';
import 'package:mesh_viewer/src/rendering/mesh_renderer.dart';
import 'package:mesh_viewer/src/rendering/mesh_renderer_kind.dart';

sealed class MeshRendererSelection {
  const MeshRendererSelection();
}

final class FlutterGpuMeshRendererSelection extends MeshRendererSelection {
  const FlutterGpuMeshRendererSelection({
    required this.availability,
    required this.meshShaders,
  });

  final FlutterGpuAvailable availability;
  final FlutterGpuMeshShaders meshShaders;
}

final class CanvasMeshRendererSelection extends MeshRendererSelection {
  const CanvasMeshRendererSelection({required this.rendererKind});

  final MeshRendererKind rendererKind;
}

final class UnavailableMeshRendererSelection extends MeshRendererSelection {
  const UnavailableMeshRendererSelection({required this.failure});

  final FlutterGpuRendererUnavailableFailure failure;
}

final class MeshRendererSelector {
  const MeshRendererSelector();

  Future<MeshRendererSelection> selectMeshRenderer(
    MeshRendererPreference rendererPreference,
  ) async {
    if (rendererPreference == MeshRendererPreference.canvas) {
      return const CanvasMeshRendererSelection(
        rendererKind: MeshRendererKind.canvas,
      );
    }
    final flutterGpuAvailability = const FlutterGpuAvailabilityProbe()
        .probeFlutterGpuAvailability();
    final String flutterGpuUnavailableReason;
    switch (flutterGpuAvailability) {
      case FlutterGpuAvailable():
        final meshShaders = await const FlutterGpuShaderLibraryLoader()
            .loadMeshShaders();
        if (meshShaders != null) {
          return FlutterGpuMeshRendererSelection(
            availability: flutterGpuAvailability,
            meshShaders: meshShaders,
          );
        }
        flutterGpuUnavailableReason =
            'the mesh_viewer shader bundle could not be loaded';
      case FlutterGpuUnavailable(:final reason):
        flutterGpuUnavailableReason = reason;
    }
    if (rendererPreference == MeshRendererPreference.flutterGpu) {
      return UnavailableMeshRendererSelection(
        failure: FlutterGpuRendererUnavailableFailure(
          reason: flutterGpuUnavailableReason,
        ),
      );
    }
    return const CanvasMeshRendererSelection(
      rendererKind: MeshRendererKind.canvasAfterFlutterGpuFailure,
    );
  }

  MeshRenderer createMeshRenderer(
    MeshRendererSelection selection,
    IndexedTriangleMesh mesh, {
    void Function(Object error)? onFlutterGpuRenderingFailed,
  }) {
    return switch (selection) {
      FlutterGpuMeshRendererSelection(
        :final availability,
        :final meshShaders,
      ) =>
        FlutterGpuMeshRenderer(
          mesh: mesh,
          availability: availability,
          meshShaders: meshShaders,
          onRenderingFailed: onFlutterGpuRenderingFailed,
        ),
      CanvasMeshRendererSelection(:final rendererKind) => CanvasMeshRenderer(
        mesh: mesh,
        kind: rendererKind,
      ),
      UnavailableMeshRendererSelection() => throw StateError(
        'no mesh renderer is available for this selection',
      ),
    };
  }
}
