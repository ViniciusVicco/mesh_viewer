import 'dart:typed_data';

import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';

import 'ply_element_value_source.dart';
import 'ply_scalar_type.dart';

/// Reads whitespace-delimited scalar values from an ASCII PLY body.
final class PlyAsciiValueSource implements PlyElementValueSource {
  /// Creates a source positioned at the first byte of the PLY body.
  PlyAsciiValueSource(this.fileBytes, {required int bodyStartOffset})
    : _nextReadOffset = _validateBodyStartOffset(fileBytes, bodyStartOffset);

  /// Complete PLY file bytes.
  final Uint8List fileBytes;
  int _nextReadOffset;

  @override
  int get remainingByteCount => fileBytes.length - _nextReadOffset;

  @override
  double readScalarAsDouble(PlyScalarType valueType) {
    final token = _readNextToken();
    final value = double.tryParse(token.text);
    if (value == null) {
      _throwInvalidValue('invalid number "${token.text}"', token.startOffset);
    }
    return value;
  }

  @override
  int readScalarAsInteger(PlyScalarType valueType) {
    if (!valueType.isInteger) {
      _throwInvalidValue(
        'cannot read ${valueType.modernName} as an integer',
        _nextReadOffset,
      );
    }
    final token = _readNextToken();
    final value = int.tryParse(token.text);
    if (value == null) {
      _throwInvalidValue('invalid integer "${token.text}"', token.startOffset);
    }
    return value;
  }

  static int _validateBodyStartOffset(
    Uint8List fileBytes,
    int bodyStartOffset,
  ) {
    if (bodyStartOffset < 0 || bodyStartOffset > fileBytes.length) {
      throw const CorruptedMeshFileFailure(
        reason: 'PLY body starts outside the file bytes',
      );
    }
    return bodyStartOffset;
  }

  _PlyAsciiToken _readNextToken() {
    while (_nextReadOffset < fileBytes.length &&
        _isWhitespace(fileBytes[_nextReadOffset])) {
      _nextReadOffset++;
    }
    if (_nextReadOffset >= fileBytes.length) {
      _throwInvalidValue('missing value', _nextReadOffset);
    }

    final tokenStartOffset = _nextReadOffset;
    while (_nextReadOffset < fileBytes.length &&
        !_isWhitespace(fileBytes[_nextReadOffset])) {
      _nextReadOffset++;
    }
    return _PlyAsciiToken(
      text: String.fromCharCodes(fileBytes, tokenStartOffset, _nextReadOffset),
      startOffset: tokenStartOffset,
    );
  }

  static bool _isWhitespace(int byte) {
    return byte == 0x20 || byte == 0x09 || byte == 0x0d || byte == 0x0a;
  }

  Never _throwInvalidValue(String problem, int offset) {
    throw CorruptedMeshFileFailure(
      reason: 'PLY body: $problem near byte $offset',
    );
  }
}

final class _PlyAsciiToken {
  const _PlyAsciiToken({required this.text, required this.startOffset});

  final String text;
  final int startOffset;
}
