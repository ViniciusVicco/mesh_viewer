import 'package:flutter_gpu/gpu.dart' as gpu;

final class FlutterGpuMeshShaders {
  const FlutterGpuMeshShaders({
    required this.vertexShader,
    required this.fragmentShader,
  });

  final gpu.Shader vertexShader;
  final gpu.Shader fragmentShader;
}

final class FlutterGpuShaderLibraryLoader {
  const FlutterGpuShaderLibraryLoader();

  static const String meshViewerShaderBundleAssetKey =
      'packages/mesh_viewer/shaders/mesh_viewer.shaderbundle';
  static const String meshLitVertexShaderName = 'MeshLitVertex';
  static const String meshLitFragmentShaderName = 'MeshLitFragment';

  Future<FlutterGpuMeshShaders?> loadMeshShaders() async {
    try {
      final shaderLibrary = await gpu.ShaderLibrary.fromAsset(
        meshViewerShaderBundleAssetKey,
      );
      final vertexShader = shaderLibrary?[meshLitVertexShaderName];
      final fragmentShader = shaderLibrary?[meshLitFragmentShaderName];
      if (vertexShader == null || fragmentShader == null) return null;
      return FlutterGpuMeshShaders(
        vertexShader: vertexShader,
        fragmentShader: fragmentShader,
      );
    } catch (_) {
      return null;
    }
  }
}
