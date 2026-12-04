import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_gpu/gpu.dart' as gpu;
import 'package:mesh_viewer/src/geometry/indexed_triangle_mesh.dart';
import 'package:mesh_viewer/src/rendering/flutter_gpu/flutter_gpu_availability_probe.dart';
import 'package:mesh_viewer/src/rendering/flutter_gpu/flutter_gpu_mesh_buffers.dart';
import 'package:mesh_viewer/src/rendering/flutter_gpu/flutter_gpu_shader_library_loader.dart';
import 'package:mesh_viewer/src/rendering/mesh_frame_parameters.dart';
import 'package:mesh_viewer/src/rendering/mesh_lighting_model.dart';
import 'package:mesh_viewer/src/rendering/mesh_renderer.dart';
import 'package:mesh_viewer/src/rendering/mesh_renderer_kind.dart';
import 'package:mesh_viewer/src/rendering/mesh_shading_mode.dart';
import 'package:mesh_viewer/src/rendering/mesh_viewer_style.dart';
import 'package:mesh_viewer/src/rendering/mesh_vertex_color_usage.dart';
import 'package:vector_math/vector_math.dart' as vector_math_32;

final class FlutterGpuMeshRenderer implements MeshRenderer {
  FlutterGpuMeshRenderer({
    required IndexedTriangleMesh mesh,
    required this.availability,
    required this.meshShaders,
    this.onRenderingFailed,
  }) : meshBuffers = FlutterGpuMeshBuffers.uploadIndexedTriangleMesh(mesh),
       meshHasVertexColors = mesh.hasVertexColors,
       renderedTriangleCount = mesh.triangleCount,
       renderPipeline = gpu.gpuContext.createRenderPipeline(
         meshShaders.vertexShader,
         meshShaders.fragmentShader,
         vertexLayout:
             FlutterGpuMeshBuffers.interleavedPositionAndNormalVertexLayout,
       ),
       hostBuffer = gpu.gpuContext.createHostBuffer(
         blockLengthInBytes: uniformHostBufferBlockLengthInBytes,
       ),
       frameInfoUniformSlot = meshShaders.vertexShader.getUniformSlot(
         frameInfoUniformBlockName,
       ),
       materialInfoUniformSlot = meshShaders.fragmentShader.getUniformSlot(
         materialInfoUniformBlockName,
       ),
       displayedColorFormat = gpu.gpuContext.defaultColorFormat;

  static const int multisampleCount = 4;
  static const bool multisamplingAllowedWithinMemoryBudget = false;
  static const int maximumFramesInFlight = 3;
  static const int uniformHostBufferBlockLengthInBytes = 4096;
  static const String frameInfoUniformBlockName = 'FrameInfo';
  static const String materialInfoUniformBlockName = 'MaterialInfo';

  final FlutterGpuAvailable availability;
  final FlutterGpuMeshShaders meshShaders;
  final FlutterGpuMeshBuffers meshBuffers;

  /// Whether the uploaded mesh provides per-vertex RGBA colors.
  final bool meshHasVertexColors;
  final gpu.RenderPipeline renderPipeline;
  final gpu.HostBuffer hostBuffer;
  final gpu.UniformSlot frameInfoUniformSlot;
  final gpu.UniformSlot materialInfoUniformSlot;
  final gpu.PixelFormat displayedColorFormat;
  final void Function(Object error)? onRenderingFailed;

  @override
  final int renderedTriangleCount;

  final List<gpu.Texture> displayedColorTextureRing = [];
  int nextDisplayedColorTextureIndex = 0;
  ui.Image? presentedImage;
  gpu.Texture? multisampleColorTexture;
  gpu.Texture? depthStencilTexture;
  int attachmentTexturesWidth = 0;
  int attachmentTexturesHeight = 0;
  FlutterGpuRenderedFrameKey? lastRenderedFrameKey;
  bool hasRenderingFailed = false;

  @override
  MeshRendererKind get kind => MeshRendererKind.flutterGpu;

  bool get usesMultisampling =>
      multisamplingAllowedWithinMemoryBudget &&
      availability.supportsOffscreenMultisampling;

  @override
  void paintMeshFrame(ui.Canvas canvas, MeshFrameParameters frameParameters) {
    final presentedImage = renderFrameWhenChangedAndReadPresentedImage(
      frameParameters,
    );
    if (presentedImage == null) return;
    canvas.drawImageRect(
      presentedImage,
      ui.Rect.fromLTWH(
        0,
        0,
        presentedImage.width.toDouble(),
        presentedImage.height.toDouble(),
      ),
      ui.Offset.zero & frameParameters.logicalViewportSize,
      ui.Paint()..filterQuality = ui.FilterQuality.low,
    );
  }

  @override
  Future<ui.Image?> renderMeshFrameToImage(
    MeshFrameParameters frameParameters,
  ) async {
    return renderFrameWhenChangedAndReadPresentedImage(
      frameParameters,
    )?.clone();
  }

  @override
  void dispose() {
    presentedImage?.dispose();
    presentedImage = null;
    displayedColorTextureRing.clear();
    multisampleColorTexture = null;
    depthStencilTexture = null;
  }

  ui.Image? renderFrameWhenChangedAndReadPresentedImage(
    MeshFrameParameters frameParameters,
  ) {
    if (hasRenderingFailed) return null;
    final frameKey = FlutterGpuRenderedFrameKey.fromFrameParameters(
      frameParameters,
    );
    final currentPresentedImage = presentedImage;
    if (currentPresentedImage != null && frameKey == lastRenderedFrameKey) {
      return currentPresentedImage;
    }
    try {
      final renderedColorTexture = renderFrame(frameParameters);
      lastRenderedFrameKey = frameKey;
      final newlyPresentedImage = renderedColorTexture.asImage();
      currentPresentedImage?.dispose();
      presentedImage = newlyPresentedImage;
      return newlyPresentedImage;
    } catch (error) {
      hasRenderingFailed = true;
      onRenderingFailed?.call(error);
      return null;
    }
  }

  gpu.Texture renderFrame(MeshFrameParameters frameParameters) {
    final gpuContext = gpu.gpuContext;
    final physicalWidth = frameParameters.physicalRenderWidth;
    final physicalHeight = frameParameters.physicalRenderHeight;
    prepareAttachmentTextures(width: physicalWidth, height: physicalHeight);
    final displayedColorTexture = takeNextDisplayedColorTexture(
      width: physicalWidth,
      height: physicalHeight,
    );

    final clearColor = premultipliedClearColor(
      frameParameters.style.backgroundColor,
    );
    final activeMultisampleColorTexture = multisampleColorTexture;
    final colorAttachment = activeMultisampleColorTexture == null
        ? gpu.ColorAttachment(
            texture: displayedColorTexture,
            clearValue: clearColor,
          )
        : gpu.ColorAttachment(
            texture: activeMultisampleColorTexture,
            resolveTexture: displayedColorTexture,
            storeAction: gpu.StoreAction.multisampleResolve,
            clearValue: clearColor,
          );
    final renderTarget = gpu.RenderTarget.singleColor(
      colorAttachment,
      depthStencilAttachment: gpu.DepthStencilAttachment(
        texture: depthStencilTexture!,
        depthClearValue: 1.0,
      ),
    );

    hostBuffer.reset();
    final frameInfoBufferView = hostBuffer.emplace(
      ByteData.sublistView(buildFrameInfoUniformValues(frameParameters)),
    );
    final materialInfoBufferView = hostBuffer.emplace(
      ByteData.sublistView(
        buildMaterialInfoUniformValues(
          frameParameters.style,
          meshHasVertexColors: meshHasVertexColors,
        ),
      ),
    );

    final commandBuffer = gpuContext.createCommandBuffer();
    final renderPass = commandBuffer.createRenderPass(renderTarget);
    renderPass.bindPipeline(renderPipeline);
    renderPass.setDepthWriteEnable(true);
    renderPass.setDepthCompareOperation(gpu.CompareFunction.less);
    renderPass.setCullMode(gpu.CullMode.none);
    renderPass.bindUniform(frameInfoUniformSlot, frameInfoBufferView);
    renderPass.bindUniform(materialInfoUniformSlot, materialInfoBufferView);
    renderPass.bindVertexBuffer(
      meshBuffers.interleavedPositionAndNormalVertexBufferView,
    );
    renderPass.bindIndexBuffer(
      meshBuffers.triangleIndexBufferView,
      gpu.IndexType.int32,
    );
    renderPass.drawIndexed(meshBuffers.indexCount);
    commandBuffer.submit();
    return displayedColorTexture;
  }

  gpu.Texture takeNextDisplayedColorTexture({
    required int width,
    required int height,
  }) {
    if (nextDisplayedColorTextureIndex == displayedColorTextureRing.length) {
      displayedColorTextureRing.add(
        gpu.gpuContext.createTexture(
          gpu.StorageMode.devicePrivate,
          width,
          height,
          format: displayedColorFormat,
        ),
      );
    }
    final displayedColorTexture =
        displayedColorTextureRing[nextDisplayedColorTextureIndex];
    nextDisplayedColorTextureIndex =
        (nextDisplayedColorTextureIndex + 1) % maximumFramesInFlight;
    return displayedColorTexture;
  }

  void prepareAttachmentTextures({required int width, required int height}) {
    final hasMatchingAttachments =
        depthStencilTexture != null &&
        attachmentTexturesWidth == width &&
        attachmentTexturesHeight == height;
    if (hasMatchingAttachments) return;
    displayedColorTextureRing.clear();
    nextDisplayedColorTextureIndex = 0;
    final sampleCount = usesMultisampling ? multisampleCount : 1;
    multisampleColorTexture = usesMultisampling
        ? createTransientAttachmentTexture(
            width: width,
            height: height,
            format: displayedColorFormat,
            sampleCount: sampleCount,
          )
        : null;
    depthStencilTexture = createTransientAttachmentTexture(
      width: width,
      height: height,
      format: availability.depthStencilFormat,
      sampleCount: sampleCount,
    );
    attachmentTexturesWidth = width;
    attachmentTexturesHeight = height;
  }

  gpu.Texture createTransientAttachmentTexture({
    required int width,
    required int height,
    required gpu.PixelFormat format,
    required int sampleCount,
  }) {
    try {
      return gpu.gpuContext.createTexture(
        gpu.StorageMode.deviceTransient,
        width,
        height,
        format: format,
        sampleCount: sampleCount,
        enableShaderReadUsage: false,
      );
    } catch (_) {
      return gpu.gpuContext.createTexture(
        gpu.StorageMode.devicePrivate,
        width,
        height,
        format: format,
        sampleCount: sampleCount,
        enableShaderReadUsage: false,
      );
    }
  }

  static vector_math_32.Vector4 premultipliedClearColor(ui.Color color) {
    return vector_math_32.Vector4(
      color.r * color.a,
      color.g * color.a,
      color.b * color.a,
      color.a,
    );
  }

  static Float32List buildFrameInfoUniformValues(
    MeshFrameParameters frameParameters,
  ) {
    final cameraMatrices = frameParameters.cameraMatrices;
    return Float32List(32)
      ..setRange(0, 16, cameraMatrices.viewProjectionMatrix.storage)
      ..setRange(16, 32, cameraMatrices.viewMatrix.storage);
  }

  /// Builds the `MaterialInfo` uniform values for [style] and the supplied
  /// mesh color capability.
  ///
  /// Uniform slot 9, the tenth value, is `1` when
  /// [MeshVertexColorUsage] selects file vertex colors and `0` otherwise.
  static Float32List buildMaterialInfoUniformValues(
    MeshViewerStyle style, {
    required bool meshHasVertexColors,
  }) {
    final meshColor = style.meshColor;
    final shouldUseFileVertexColors =
        MeshVertexColorUsage.shouldUseFileVertexColors(
          style,
          meshHasVertexColors: meshHasVertexColors,
        );
    return Float32List.fromList([
      meshColor.r,
      meshColor.g,
      meshColor.b,
      meshColor.a,
      MeshLightingModel.ambientStrength,
      MeshLightingModel.diffuseStrength,
      MeshLightingModel.specularStrength,
      MeshLightingModel.specularShininess,
      style.shadingMode == MeshShadingMode.flat ? 1 : 0,
      shouldUseFileVertexColors ? 1 : 0,
      0,
      0,
    ]);
  }
}

final class FlutterGpuRenderedFrameKey {
  FlutterGpuRenderedFrameKey({
    required this.physicalWidth,
    required this.physicalHeight,
    required this.viewProjectionValues,
    required this.style,
  });

  factory FlutterGpuRenderedFrameKey.fromFrameParameters(
    MeshFrameParameters frameParameters,
  ) {
    return FlutterGpuRenderedFrameKey(
      physicalWidth: frameParameters.physicalRenderWidth,
      physicalHeight: frameParameters.physicalRenderHeight,
      viewProjectionValues: Float64List.fromList(
        frameParameters.cameraMatrices.viewProjectionMatrix.storage,
      ),
      style: frameParameters.style,
    );
  }

  final int physicalWidth;
  final int physicalHeight;
  final Float64List viewProjectionValues;
  final MeshViewerStyle style;

  @override
  bool operator ==(Object other) {
    if (other is! FlutterGpuRenderedFrameKey ||
        other.physicalWidth != physicalWidth ||
        other.physicalHeight != physicalHeight ||
        other.style != style) {
      return false;
    }
    for (var valueIndex = 0; valueIndex < 16; valueIndex++) {
      if (other.viewProjectionValues[valueIndex] !=
          viewProjectionValues[valueIndex]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    physicalWidth,
    physicalHeight,
    style,
    Object.hashAll(viewProjectionValues),
  );
}
