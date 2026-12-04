import 'dart:typed_data';

import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';

import 'ply_header.dart';
import 'ply_scalar_type.dart';

/// Parses the scalar declarations and metadata in a PLY header.
final class PlyHeaderParser {
  /// Creates a PLY header parser.
  const PlyHeaderParser();

  /// Maximum number of bytes allowed through the end of a PLY header line.
  static const int maximumHeaderLengthInBytes = 65536;

  /// Checks for `ply` followed by LF or CRLF, with an optional UTF-8 BOM.
  static bool startsWithPlyMagic(Uint8List fileBytes) {
    var magicOffset = 0;
    if (_hasUtf8ByteOrderMark(fileBytes)) magicOffset = 3;
    if (fileBytes.length < magicOffset + 4) return false;
    return fileBytes[magicOffset] == 0x70 &&
        fileBytes[magicOffset + 1] == 0x6C &&
        fileBytes[magicOffset + 2] == 0x79 &&
        (fileBytes[magicOffset + 3] == 0x0A ||
            (fileBytes.length >= magicOffset + 5 &&
                fileBytes[magicOffset + 3] == 0x0D &&
                fileBytes[magicOffset + 4] == 0x0A));
  }

  /// Parses [fileBytes] and returns the header and absolute body offset.
  PlyHeader parseHeader(Uint8List fileBytes) {
    var lineStartOffset = 0;
    var lineNumber = 0;
    var firstLineContentStartOffset = 0;
    final hasUtf8ByteOrderMark = _hasUtf8ByteOrderMark(fileBytes);
    if (hasUtf8ByteOrderMark) firstLineContentStartOffset = 3;

    PlyBodyEncoding? bodyEncoding;
    final elements = <PlyElementDefinition>[];
    String? currentElementName;
    int? currentElementCount;
    List<PlyPropertyDefinition>? currentElementProperties;

    void finishCurrentElement() {
      final elementName = currentElementName;
      final elementCount = currentElementCount;
      final elementProperties = currentElementProperties;
      if (elementName == null ||
          elementCount == null ||
          elementProperties == null) {
        return;
      }
      elements.add(
        PlyElementDefinition(
          name: elementName,
          count: elementCount,
          properties: elementProperties,
        ),
      );
    }

    if (fileBytes.isEmpty) {
      _throwHeaderFailure(1, 'first line must be "ply"');
    }

    while (lineStartOffset < fileBytes.length) {
      lineNumber++;
      final newlineOffset = _findNextLineFeed(
        fileBytes,
        lineStartOffset,
        maximumOffsetExclusive: maximumHeaderLengthInBytes,
      );
      if (newlineOffset == null &&
          (lineStartOffset >= maximumHeaderLengthInBytes ||
              fileBytes.length > maximumHeaderLengthInBytes)) {
        _throwHeaderFailure(
          lineNumber,
          'end_header was not found within '
          '$maximumHeaderLengthInBytes bytes',
        );
      }
      final lineEndOffset = newlineOffset ?? fileBytes.length;
      final contentEndOffset =
          lineEndOffset > lineStartOffset &&
              fileBytes[lineEndOffset - 1] == 0x0D
          ? lineEndOffset - 1
          : lineEndOffset;
      final lineContentStartOffset = lineNumber == 1
          ? firstLineContentStartOffset
          : lineStartOffset;

      _validateAsciiHeaderBytes(
        fileBytes,
        lineContentStartOffset,
        contentEndOffset,
        lineNumber,
      );
      final line = String.fromCharCodes(
        fileBytes,
        lineContentStartOffset,
        contentEndOffset,
      );
      final tokens = _splitHeaderLineIntoTokens(line);

      if (lineNumber == 1) {
        if (tokens.length != 1 || tokens.first != 'ply') {
          _throwHeaderFailure(lineNumber, 'first line must be "ply"');
        }
      } else if (tokens.isEmpty) {
        _throwHeaderFailure(lineNumber, 'line is empty');
      } else {
        final directive = tokens.first;
        if (directive == 'end_header') {
          if (tokens.length != 1) {
            _throwHeaderFailure(
              lineNumber,
              '"end_header" must not have arguments',
            );
          }
          if (bodyEncoding == null) {
            _throwHeaderFailure(lineNumber, 'missing format line');
          }
          if (newlineOffset == null) {
            _throwHeaderFailure(
              lineNumber,
              '"end_header" must have a line terminator',
            );
          }
          final bodyStartOffset = newlineOffset + 1;
          if (bodyStartOffset > maximumHeaderLengthInBytes) {
            _throwHeaderFailure(
              lineNumber,
              'end_header is beyond $maximumHeaderLengthInBytes bytes',
            );
          }
          finishCurrentElement();
          return PlyHeader(
            bodyEncoding: bodyEncoding,
            elements: elements,
            bodyStartOffset: bodyStartOffset,
          );
        }
        if (directive == 'format') {
          if (bodyEncoding != null) {
            _throwHeaderFailure(lineNumber, 'duplicate format line');
          }
          if (tokens.length != 3) {
            _throwHeaderFailure(
              lineNumber,
              'format requires an encoding and version',
            );
          }
          if (tokens[2] != '1.0') {
            _throwHeaderFailure(
              lineNumber,
              'unsupported format version "${tokens[2]}"',
            );
          }
          bodyEncoding = _parseBodyEncoding(tokens[1], lineNumber);
        } else if (directive == 'comment' || directive == 'obj_info') {
        } else if (directive == 'element') {
          if (tokens.length != 3) {
            _throwHeaderFailure(
              lineNumber,
              'element requires a name and count',
            );
          }
          final elementCount = int.tryParse(tokens[2]);
          if (elementCount == null || elementCount < 0) {
            _throwHeaderFailure(
              lineNumber,
              'element count must be a non-negative integer',
            );
          }
          finishCurrentElement();
          currentElementName = tokens[1];
          currentElementCount = elementCount;
          currentElementProperties = <PlyPropertyDefinition>[];
        } else if (directive == 'property') {
          final elementProperties = currentElementProperties;
          if (elementProperties == null) {
            _throwHeaderFailure(
              lineNumber,
              'property appears before an element',
            );
          }
          elementProperties.add(_parseProperty(tokens, lineNumber));
        } else {
          _throwHeaderFailure(lineNumber, 'unknown directive "$directive"');
        }
      }

      final nextLineStartOffset = newlineOffset == null
          ? fileBytes.length
          : newlineOffset + 1;
      if (nextLineStartOffset > maximumHeaderLengthInBytes) {
        _throwHeaderFailure(
          lineNumber,
          'end_header was not found within $maximumHeaderLengthInBytes bytes',
        );
      }
      if (newlineOffset == null) break;
      lineStartOffset = nextLineStartOffset;
    }

    _throwHeaderFailure(
      lineNumber == 0 ? 1 : lineNumber,
      'end_header was not found within $maximumHeaderLengthInBytes bytes',
    );
  }

  static PlyBodyEncoding _parseBodyEncoding(String name, int lineNumber) {
    return switch (name) {
      'ascii' => PlyBodyEncoding.ascii,
      'binary_little_endian' => PlyBodyEncoding.binaryLittleEndian,
      'binary_big_endian' => PlyBodyEncoding.binaryBigEndian,
      _ => _throwHeaderFailure(lineNumber, 'unknown format encoding "$name"'),
    };
  }

  static PlyPropertyDefinition _parseProperty(
    List<String> tokens,
    int lineNumber,
  ) {
    if (tokens.length == 3) {
      final valueType = PlyScalarType.fromHeaderName(tokens[1]);
      if (valueType == null) {
        _throwHeaderFailure(lineNumber, 'unknown scalar type "${tokens[1]}"');
      }
      return PlyScalarPropertyDefinition(name: tokens[2], valueType: valueType);
    }
    if (tokens.length == 5 && tokens[1] == 'list') {
      final countType = PlyScalarType.fromHeaderName(tokens[2]);
      if (countType == null) {
        _throwHeaderFailure(lineNumber, 'unknown scalar type "${tokens[2]}"');
      }
      if (!countType.isInteger) {
        _throwHeaderFailure(
          lineNumber,
          'list count type "${tokens[2]}" must be an integer scalar type',
        );
      }
      final itemType = PlyScalarType.fromHeaderName(tokens[3]);
      if (itemType == null) {
        _throwHeaderFailure(lineNumber, 'unknown scalar type "${tokens[3]}"');
      }
      return PlyListPropertyDefinition(
        name: tokens[4],
        countType: countType,
        itemType: itemType,
      );
    }
    _throwHeaderFailure(
      lineNumber,
      'property requires a scalar type and name or a list definition',
    );
  }

  static List<String> _splitHeaderLineIntoTokens(String line) {
    return line
        .split(RegExp(r'[ \t]+'))
        .where((token) => token.isNotEmpty)
        .toList(growable: false);
  }

  static void _validateAsciiHeaderBytes(
    Uint8List fileBytes,
    int startOffset,
    int endOffset,
    int lineNumber,
  ) {
    for (var offset = startOffset; offset < endOffset; offset++) {
      if (fileBytes[offset] > 0x7F) {
        _throwHeaderFailure(
          lineNumber,
          'header contains a non-ASCII byte at offset $offset',
        );
      }
    }
  }

  static int? _findNextLineFeed(
    Uint8List fileBytes,
    int startOffset, {
    required int maximumOffsetExclusive,
  }) {
    final scanEndOffset = fileBytes.length < maximumOffsetExclusive
        ? fileBytes.length
        : maximumOffsetExclusive;
    for (var offset = startOffset; offset < scanEndOffset; offset++) {
      if (fileBytes[offset] == 0x0A) return offset;
    }
    return null;
  }

  static bool _hasUtf8ByteOrderMark(Uint8List fileBytes) {
    return fileBytes.length >= 3 &&
        fileBytes[0] == 0xEF &&
        fileBytes[1] == 0xBB &&
        fileBytes[2] == 0xBF;
  }

  static Never _throwHeaderFailure(int lineNumber, String problem) {
    throw CorruptedMeshFileFailure(
      reason: 'PLY header line $lineNumber: $problem',
    );
  }
}
