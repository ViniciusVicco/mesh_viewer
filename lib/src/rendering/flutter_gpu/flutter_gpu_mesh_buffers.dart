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
    final interleavedPositionsAndNormals = Float32List(
      vertexCount * floatsPerInterleavedVertex,
    );
    for (var vertexIndex = 0; vertexIndex < vertexCount; vertexIndex++) {
      final sourceOffset = vertexIndex * 3;
      final interleavedOffset = vertexIndex * floatsPerInterleavedVertex;
      interleavedPositionsAndNormals[interleavedOffset] =
          vertexPositions[sourceOffset];
      interleavedPositionsAndNormals[interleavedOffset + 1] =
          vertexPositions[sourceOffset + 1];
      interleavedPositionsAndNormals[interleavedOffset + 2] =
          vertexPositions[sourceOffset + 2];
      interleavedPositionsAndNormals[interleavedOffset + 3] =
          vertexNormals?[sourceOffset] ?? 0;
      interleavedPositionsAndNormals[interleavedOffset + 4] =
          vertexNormals?[sourceOffset + 1] ?? 1;
      interleavedPositionsAndNormals[interleavedOffset + 5] =
          vertexNormals?[sourceOffset + 2] ?? 0;
    }
    final gpuContext = gpu.gpuContext;
    final vertexDeviceBuffer = gpuContext.createDeviceBufferWithCopy(
      ByteData.sublistView(interleavedPositionsAndNormals),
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

  static const int floatsPerInterleavedVertex = 6;
  static const int interleavedVertexStrideInBytes = 24;
  static const int normalOffsetInBytes = 12;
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
            ],
          ),
        ],
      );

  final gpu.BufferView interleavedPositionAndNormalVertexBufferView;
  final gpu.BufferView triangleIndexBufferView;
  final int indexCount;
}
