import 'package:flutter_gpu/gpu.dart' as gpu;

sealed class FlutterGpuAvailability {
  const FlutterGpuAvailability();
}

final class FlutterGpuAvailable extends FlutterGpuAvailability {
  const FlutterGpuAvailable({
    required this.supportsOffscreenMultisampling,
    required this.depthStencilFormat,
  });

  final bool supportsOffscreenMultisampling;
  final gpu.PixelFormat depthStencilFormat;
}

final class FlutterGpuUnavailable extends FlutterGpuAvailability {
  const FlutterGpuUnavailable({required this.reason});

  final String reason;
}

final class FlutterGpuAvailabilityProbe {
  const FlutterGpuAvailabilityProbe();

  FlutterGpuAvailability probeFlutterGpuAvailability() {
    try {
      final gpuContext = gpu.gpuContext;
      final depthStencilFormat = gpuContext.defaultDepthStencilFormat;
      if (depthStencilFormat == gpu.PixelFormat.unknown) {
        return const FlutterGpuUnavailable(
          reason: 'the GPU has no depth and stencil texture format',
        );
      }
      return FlutterGpuAvailable(
        supportsOffscreenMultisampling: gpuContext.doesSupportOffscreenMSAA,
        depthStencilFormat: depthStencilFormat,
      );
    } catch (error) {
      return FlutterGpuUnavailable(reason: error.toString());
    }
  }
}
