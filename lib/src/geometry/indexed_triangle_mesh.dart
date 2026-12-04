import 'dart:typed_data';

import 'package:mesh_viewer/src/geometry/axis_aligned_bounding_box.dart';

/// Stores indexed triangle geometry and its optional file-provided attributes.
final class IndexedTriangleMesh {
  /// Creates indexed triangle mesh data.
  IndexedTriangleMesh({
    required this.vertexPositions,
    required this.triangleVertexIndices,
    required this.boundingBox,
    this.vertexNormals,
    this.vertexColorsRgba,
    this.triangleColorsRgba,
    this.originalCenterX = 0,
    this.originalCenterY = 0,
    this.originalCenterZ = 0,
  });

  /// Number of bytes used for each RGBA color.
  static const int colorChannelCount = 4;

  /// Vertex positions as consecutive x, y, and z values.
  final Float32List vertexPositions;

  /// Vertex indexes as consecutive indexes for each triangle.
  final Uint32List triangleVertexIndices;

  /// Optional vertex normals as consecutive x, y, and z values.
  final Float32List? vertexNormals;

  /// Optional RGBA colors stored once for each vertex.
  final Uint8List? vertexColorsRgba;

  /// Optional RGBA colors stored once for each triangle.
  final Uint8List? triangleColorsRgba;

  /// Axis-aligned bounds of the mesh in its centered coordinate space.
  final AxisAlignedBoundingBox boundingBox;

  /// Original mesh center on the x axis before centering.
  final double originalCenterX;

  /// Original mesh center on the y axis before centering.
  final double originalCenterY;

  /// Original mesh center on the z axis before centering.
  final double originalCenterZ;

  /// Number of vertices represented by [vertexPositions].
  int get vertexCount => vertexPositions.length ~/ 3;

  /// Number of triangles represented by [triangleVertexIndices].
  int get triangleCount => triangleVertexIndices.length ~/ 3;

  /// Whether per-vertex RGBA colors are available.
  bool get hasVertexColors => vertexColorsRgba != null;

  /// Whether per-triangle RGBA colors are available.
  bool get hasTriangleColors => triangleColorsRgba != null;

  /// Bounds before the mesh was centered.
  AxisAlignedBoundingBox get originalBoundingBox => boundingBox.translatedBy(
    originalCenterX,
    originalCenterY,
    originalCenterZ,
  );

  /// Creates a copy with selected geometry or metadata values replaced.
  IndexedTriangleMesh copyWith({
    Float32List? vertexPositions,
    Uint32List? triangleVertexIndices,
    AxisAlignedBoundingBox? boundingBox,
    Float32List? vertexNormals,
    Uint8List? vertexColorsRgba,
    Uint8List? triangleColorsRgba,
    bool removeTriangleColors = false,
    double? originalCenterX,
    double? originalCenterY,
    double? originalCenterZ,
  }) {
    return IndexedTriangleMesh(
      vertexPositions: vertexPositions ?? this.vertexPositions,
      triangleVertexIndices:
          triangleVertexIndices ?? this.triangleVertexIndices,
      boundingBox: boundingBox ?? this.boundingBox,
      vertexNormals: vertexNormals ?? this.vertexNormals,
      vertexColorsRgba: vertexColorsRgba ?? this.vertexColorsRgba,
      triangleColorsRgba: removeTriangleColors
          ? null
          : triangleColorsRgba ?? this.triangleColorsRgba,
      originalCenterX: originalCenterX ?? this.originalCenterX,
      originalCenterY: originalCenterY ?? this.originalCenterY,
      originalCenterZ: originalCenterZ ?? this.originalCenterZ,
    );
  }

  /// Creates a copy with [vertexNormals] as its normal data.
  IndexedTriangleMesh copyWithVertexNormals(Float32List vertexNormals) {
    return copyWith(vertexNormals: vertexNormals);
  }
}
