import 'dart:typed_data';

import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';

enum StlEncoding { binary, ascii }

final class StlEncodingDetection {
  const StlEncodingDetection({
    required this.encoding,
    required this.binaryTriangleCount,
  });

  final StlEncoding encoding;
  final int binaryTriangleCount;
}

final class StlEncodingDetector {
  const StlEncodingDetector();

  static const int binaryHeaderLengthInBytes = 80;
  static const int binaryPreambleLengthInBytes = 84;
  static const int binaryTriangleRecordLengthInBytes = 50;
  static const int asciiDetectionWindowInBytes = 4096;

  StlEncodingDetection detectEncoding(Uint8List fileBytes) {
    final fileLength = fileBytes.length;
    final hasBinaryPreamble = fileLength >= binaryPreambleLengthInBytes;
    final headerTriangleCount = hasBinaryPreamble
        ? ByteData.sublistView(
            fileBytes,
          ).getUint32(binaryHeaderLengthInBytes, Endian.little)
        : 0;
    final headerDeclaredLength =
        binaryPreambleLengthInBytes +
        binaryTriangleRecordLengthInBytes * headerTriangleCount;

    if (hasBinaryPreamble && headerDeclaredLength == fileLength) {
      return StlEncodingDetection(
        encoding: StlEncoding.binary,
        binaryTriangleCount: headerTriangleCount,
      );
    }
    if (startsWithSolidKeywordAndMentionsFacetOrVertex(fileBytes)) {
      return const StlEncodingDetection(
        encoding: StlEncoding.ascii,
        binaryTriangleCount: 0,
      );
    }
    if (hasBinaryPreamble) {
      final binaryBodyLength = fileLength - binaryPreambleLengthInBytes;
      final triangleCountDerivedFromLength =
          binaryBodyLength ~/ binaryTriangleRecordLengthInBytes;
      final bodyIsWholeRecords =
          binaryBodyLength % binaryTriangleRecordLengthInBytes == 0;
      if (bodyIsWholeRecords && triangleCountDerivedFromLength > 0) {
        return StlEncodingDetection(
          encoding: StlEncoding.binary,
          binaryTriangleCount: triangleCountDerivedFromLength,
        );
      }
      if (headerTriangleCount > 0 && fileLength > headerDeclaredLength) {
        return StlEncodingDetection(
          encoding: StlEncoding.binary,
          binaryTriangleCount: headerTriangleCount,
        );
      }
    }
    throw const CorruptedMeshFileFailure(
      reason: 'the file is neither a complete binary STL nor an ASCII STL',
    );
  }

  bool looksLikeStlContent(Uint8List fileBytes) {
    try {
      detectEncoding(fileBytes);
      return true;
    } on CorruptedMeshFileFailure {
      return false;
    }
  }

  bool startsWithSolidKeywordAndMentionsFacetOrVertex(Uint8List fileBytes) {
    var readOffset = 0;
    final hasUtf8ByteOrderMark =
        fileBytes.length >= 3 &&
        fileBytes[0] == 0xEF &&
        fileBytes[1] == 0xBB &&
        fileBytes[2] == 0xBF;
    if (hasUtf8ByteOrderMark) readOffset = 3;
    while (readOffset < fileBytes.length &&
        isAsciiWhitespaceByte(fileBytes[readOffset])) {
      readOffset++;
    }
    if (!matchesLowercaseAsciiWordAt(fileBytes, readOffset, 'solid')) {
      return false;
    }
    final detectionWindowEnd = fileBytes.length < asciiDetectionWindowInBytes
        ? fileBytes.length
        : asciiDetectionWindowInBytes;
    for (
      var searchOffset = readOffset + 5;
      searchOffset < detectionWindowEnd;
      searchOffset++
    ) {
      if (matchesLowercaseAsciiWordAt(fileBytes, searchOffset, 'facet') ||
          matchesLowercaseAsciiWordAt(fileBytes, searchOffset, 'vertex')) {
        return true;
      }
    }
    return false;
  }

  static bool isAsciiWhitespaceByte(int byte) {
    return byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D;
  }

  static bool matchesLowercaseAsciiWordAt(
    Uint8List fileBytes,
    int startOffset,
    String lowercaseWord,
  ) {
    if (startOffset + lowercaseWord.length > fileBytes.length) return false;
    for (
      var characterIndex = 0;
      characterIndex < lowercaseWord.length;
      characterIndex++
    ) {
      final fileByte = fileBytes[startOffset + characterIndex];
      final lowercaseFileByte = fileByte >= 0x41 && fileByte <= 0x5A
          ? fileByte + 0x20
          : fileByte;
      if (lowercaseFileByte != lowercaseWord.codeUnitAt(characterIndex)) {
        return false;
      }
    }
    return true;
  }
}
