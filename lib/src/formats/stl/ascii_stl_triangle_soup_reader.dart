import 'dart:typed_data';

import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';
import 'package:mesh_viewer/src/formats/stl/stl_encoding_detector.dart';
import 'package:mesh_viewer/src/geometry/triangle_soup.dart';

final class AsciiStlTriangleSoupReader {
  const AsciiStlTriangleSoupReader();

  static const int initialCornerFloatCapacity = 9 * 1024;
  static const int cornersPerTriangle = 3;

  TriangleSoup readTriangleSoup(
    Uint8List fileBytes, {
    required int maximumTriangleCount,
  }) {
    final asciiTokenCursor = AsciiStlTokenCursor(fileBytes);
    var cornerPositions = Float32List(initialCornerFloatCapacity);
    var writtenFloatCount = 0;
    var acceptedTriangleCount = 0;
    var discardedNonFiniteTriangleCount = 0;
    final pendingTriangleCoordinates = Float64List(
      TriangleSoup.floatsPerTriangle,
    );
    var pendingCornerCount = 0;
    var pendingTriangleIsFinite = true;

    while (asciiTokenCursor.moveToNextToken()) {
      if (!asciiTokenCursor.currentTokenEqualsLowercaseWord('vertex')) {
        continue;
      }
      for (var axisIndex = 0; axisIndex < 3; axisIndex++) {
        final coordinate = asciiTokenCursor.readNextTokenAsDouble();
        if (coordinate == null) {
          throw CorruptedMeshFileFailure(
            reason:
                'invalid number after "vertex" near byte ${asciiTokenCursor.currentTokenStartOffset}',
          );
        }
        if (!coordinate.isFinite) pendingTriangleIsFinite = false;
        pendingTriangleCoordinates[pendingCornerCount * 3 + axisIndex] =
            coordinate;
      }
      pendingCornerCount++;
      if (pendingCornerCount < cornersPerTriangle) continue;

      if (pendingTriangleIsFinite) {
        if (writtenFloatCount + TriangleSoup.floatsPerTriangle >
            cornerPositions.length) {
          cornerPositions = Float32List(cornerPositions.length * 2)
            ..setRange(0, writtenFloatCount, cornerPositions);
        }
        for (
          var floatIndex = 0;
          floatIndex < TriangleSoup.floatsPerTriangle;
          floatIndex++
        ) {
          cornerPositions[writtenFloatCount + floatIndex] =
              pendingTriangleCoordinates[floatIndex];
        }
        writtenFloatCount += TriangleSoup.floatsPerTriangle;
        acceptedTriangleCount++;
        if (acceptedTriangleCount > maximumTriangleCount) {
          throw MeshTriangleLimitExceededFailure(
            triangleCount: acceptedTriangleCount,
            maximumTriangleCount: maximumTriangleCount,
          );
        }
      } else {
        discardedNonFiniteTriangleCount++;
      }
      pendingCornerCount = 0;
      pendingTriangleIsFinite = true;
    }

    if (pendingCornerCount != 0) {
      throw const CorruptedMeshFileFailure(
        reason: 'the number of ASCII STL vertices is not a multiple of 3',
      );
    }
    return TriangleSoup(
      cornerPositions: cornerPositions.sublist(0, writtenFloatCount),
      discardedNonFiniteTriangleCount: discardedNonFiniteTriangleCount,
    );
  }
}

final class AsciiStlTokenCursor {
  AsciiStlTokenCursor(this.fileBytes);

  final Uint8List fileBytes;
  int nextReadOffset = 0;
  int currentTokenStartOffset = 0;
  int currentTokenEndOffset = 0;

  bool moveToNextToken() {
    final fileLength = fileBytes.length;
    while (nextReadOffset < fileLength &&
        StlEncodingDetector.isAsciiWhitespaceByte(fileBytes[nextReadOffset])) {
      nextReadOffset++;
    }
    if (nextReadOffset >= fileLength) return false;
    currentTokenStartOffset = nextReadOffset;
    while (nextReadOffset < fileLength &&
        !StlEncodingDetector.isAsciiWhitespaceByte(fileBytes[nextReadOffset])) {
      nextReadOffset++;
    }
    currentTokenEndOffset = nextReadOffset;
    return true;
  }

  bool currentTokenEqualsLowercaseWord(String lowercaseWord) {
    final tokenLength = currentTokenEndOffset - currentTokenStartOffset;
    return tokenLength == lowercaseWord.length &&
        StlEncodingDetector.matchesLowercaseAsciiWordAt(
          fileBytes,
          currentTokenStartOffset,
          lowercaseWord,
        );
  }

  double? readNextTokenAsDouble() {
    if (!moveToNextToken()) return null;
    return double.tryParse(
      String.fromCharCodes(
        fileBytes,
        currentTokenStartOffset,
        currentTokenEndOffset,
      ),
    );
  }
}
