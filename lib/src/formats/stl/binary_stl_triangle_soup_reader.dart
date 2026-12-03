import 'dart:typed_data';

import 'package:mesh_viewer/src/formats/stl/stl_encoding_detector.dart';
import 'package:mesh_viewer/src/geometry/triangle_soup.dart';

final class BinaryStlTriangleSoupReader {
  const BinaryStlTriangleSoupReader();

  static const int firstVertexOffsetInTriangleRecord = 12;
  static const int bytesPerFloat = 4;

  TriangleSoup readTriangleSoup(
    Uint8List fileBytes, {
    required int triangleCount,
  }) {
    final fileByteData = ByteData.sublistView(fileBytes);
    final cornerPositions = Float32List(
      triangleCount * TriangleSoup.floatsPerTriangle,
    );
    var writtenFloatCount = 0;
    var discardedNonFiniteTriangleCount = 0;

    for (
      var triangleIndex = 0;
      triangleIndex < triangleCount;
      triangleIndex++
    ) {
      final firstVertexOffset =
          StlEncodingDetector.binaryPreambleLengthInBytes +
          triangleIndex *
              StlEncodingDetector.binaryTriangleRecordLengthInBytes +
          firstVertexOffsetInTriangleRecord;
      var triangleIsFinite = true;
      for (
        var floatIndex = 0;
        floatIndex < TriangleSoup.floatsPerTriangle;
        floatIndex++
      ) {
        final coordinate = fileByteData.getFloat32(
          firstVertexOffset + floatIndex * bytesPerFloat,
          Endian.little,
        );
        if (!coordinate.isFinite) triangleIsFinite = false;
        cornerPositions[writtenFloatCount + floatIndex] = coordinate;
      }
      if (triangleIsFinite) {
        writtenFloatCount += TriangleSoup.floatsPerTriangle;
      } else {
        discardedNonFiniteTriangleCount++;
      }
    }

    return TriangleSoup(
      cornerPositions: writtenFloatCount == cornerPositions.length
          ? cornerPositions
          : cornerPositions.sublist(0, writtenFloatCount),
      discardedNonFiniteTriangleCount: discardedNonFiniteTriangleCount,
    );
  }
}
