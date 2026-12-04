import 'dart:typed_data';

import 'package:flutter_gpu/gpu.dart' as gpu;
import 'package:mesh_viewer/src/geometry/indexed_triangle_mesh.dart';

final class FlutterGpuMeshBuffers {
  FlutterGpuMeshBuffers._({
    required this.interleavedPositionAndNormalVertexBufferView,
    required this.triangleIndexBufferView,
    required this.indexCount,
  });

  factory FlutterGpuMeshBuffers.uploadIndexedTriangleMesh(
    IndexedTriangleMesh mesh,
  ) {
    final vertexPositions = mesh.vertexPositions;
    final vertexNormals = mesh.vertexNormals;
    final vertexCount = mesh.vertexCount;
    final interleavedPositionsNormalsAndColors = Float32List(
      vertexCount * floatsPerInterleavedVertex,
    );
    final vertexColorsRgba = mesh.vertexColorsRgba;
    for (var vertexIndex = 0; vertexIndex < vertexCount; vertexIndex++) {
      final sourceOffset = vertexIndex * 3;
      final interleavedOffset = vertexIndex * floatsPerInterleavedVertex;
      interleavedPositionsNormalsAndColors[interleavedOffset] =
          vertexPositions[sourceOffset];
      interleavedPositionsNormalsAndColors[interleavedOffset + 1] =
          vertexPositions[sourceOffset + 1];
      interleavedPositionsNormalsAndColors[interleavedOffset + 2] =
          vertexPositions[sourceOffset + 2];
      interleavedPositionsNormalsAndColors[interleavedOffset + 3] =
          vertexNormals?[sourceOffset] ?? 0;
      interleavedPositionsNormalsAndColors[interleavedOffset + 4] =
          vertexNormals?[sourceOffset + 1] ?? 1;
      interleavedPositionsNormalsAndColors[interleavedOffset + 5] =
          vertexNormals?[sourceOffset + 2] ?? 0;
      final colorOffset = vertexIndex * IndexedTriangleMesh.colorChannelCount;
      interleavedPositionsNormalsAndColors[interleavedOffset + 6] =
          vertexColorsRgba == null ? 1 : vertexColorsRgba[colorOffset] / 255;
      interleavedPositionsNormalsAndColors[interleavedOffset +
          7] = vertexColorsRgba == null
          ? 1
          : vertexColorsRgba[colorOffset + 1] / 255;
      interleavedPositionsNormalsAndColors[interleavedOffset +
          8] = vertexColorsRgba == null
          ? 1
          : vertexColorsRgba[colorOffset + 2] / 255;
      interleavedPositionsNormalsAndColors[interleavedOffset +
          9] = vertexColorsRgba == null
          ? 1
          : vertexColorsRgba[colorOffset + 3] / 255;
    }
    final gpuContext = gpu.gpuContext;
    final vertexDeviceBuffer = gpuContext.createDeviceBufferWithCopy(
      ByteData.sublistView(interleavedPositionsNormalsAndColors),
    );
    final indexDeviceBuffer = gpuContext.createDeviceBufferWithCopy(
      ByteData.sublistView(mesh.triangleVertexIndices),
    );
    return FlutterGpuMeshBuffers._(
      interleavedPositionAndNormalVertexBufferView: gpu.BufferView(
        vertexDeviceBuffer,
        offsetInBytes: 0,
        lengthInBytes: vertexDeviceBuffer.sizeInBytes,
      ),
      triangleIndexBufferView: gpu.BufferView(
        indexDeviceBuffer,
        offsetInBytes: 0,
        lengthInBytes: indexDeviceBuffer.sizeInBytes,
      ),
      indexCount: mesh.triangleVertexIndices.length,
    );
  }

  static const int floatsPerInterleavedVertex = 10;
  static const int interleavedVertexStrideInBytes = 40;
  static const int normalOffsetInBytes = 12;

  /// Byte offset of the first RGBA color component in each interleaved vertex.
  static const int colorOffsetInBytes = 24;
  static const gpu.VertexLayout interleavedPositionAndNormalVertexLayout =
      gpu.VertexLayout(
        buffers: [
          gpu.VertexBuffer(
            strideInBytes: interleavedVertexStrideInBytes,
            attributes: [
              gpu.VertexAttribute(
                name: 'position',
                format: gpu.VertexFormat.float32x3,
              ),
              gpu.VertexAttribute(
                name: 'normal',
                format: gpu.VertexFormat.float32x3,
                offsetInBytes: normalOffsetInBytes,
              ),
              gpu.VertexAttribute(
                name: 'color',
                format: gpu.VertexFormat.float32x4,
                offsetInBytes: colorOffsetInBytes,
              ),
            ],
          ),
        ],
      );

  final gpu.BufferView interleavedPositionAndNormalVertexBufferView;
  final gpu.BufferView triangleIndexBufferView;
  final int indexCount;
}
