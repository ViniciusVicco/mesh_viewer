import 'dart:typed_data';

import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';

import 'ply_element_value_source.dart';
import 'ply_scalar_type.dart';

/// Reads fixed-width scalar values from a binary PLY body.
final class PlyBinaryValueSource implements PlyElementValueSource {
  /// Creates a source positioned at the first byte of the PLY body.
  PlyBinaryValueSource(
    Uint8List fileBytes, {
    required int bodyStartOffset,
    required this.endian,
  }) : _fileByteData = ByteData.sublistView(fileBytes),
       _nextReadOffset = _validateBodyStartOffset(
         fileBytes.length,
         bodyStartOffset,
       );

  final ByteData _fileByteData;

  /// Byte order used by the binary PLY body.
  final Endian endian;
  int _nextReadOffset;

  @override
  int get remainingByteCount => _fileByteData.lengthInBytes - _nextReadOffset;

  @override
  double readScalarAsDouble(PlyScalarType valueType) {
    return switch (valueType) {
      PlyScalarType.int8 => _readIntegerAsDouble(1, _fileByteData.getInt8),
      PlyScalarType.uint8 => _readIntegerAsDouble(1, _fileByteData.getUint8),
      PlyScalarType.int16 => _readIntegerAsDouble(
        2,
        (offset) => _fileByteData.getInt16(offset, endian),
      ),
      PlyScalarType.uint16 => _readIntegerAsDouble(
        2,
        (offset) => _fileByteData.getUint16(offset, endian),
      ),
      PlyScalarType.int32 => _readIntegerAsDouble(
        4,
        (offset) => _fileByteData.getInt32(offset, endian),
      ),
      PlyScalarType.uint32 => _readIntegerAsDouble(
        4,
        (offset) => _fileByteData.getUint32(offset, endian),
      ),
      PlyScalarType.float32 => _readValue(
        4,
        (offset) => _fileByteData.getFloat32(offset, endian),
      ),
      PlyScalarType.float64 => _readValue(
        8,
        (offset) => _fileByteData.getFloat64(offset, endian),
      ),
    };
  }

  @override
  int readScalarAsInteger(PlyScalarType valueType) {
    if (!valueType.isInteger) {
      _throwInvalidValue(
        'cannot read ${valueType.modernName} as an integer',
        _nextReadOffset,
      );
    }
    return switch (valueType) {
      PlyScalarType.int8 => _readValue(1, _fileByteData.getInt8),
      PlyScalarType.uint8 => _readValue(1, _fileByteData.getUint8),
      PlyScalarType.int16 => _readValue(
        2,
        (offset) => _fileByteData.getInt16(offset, endian),
      ),
      PlyScalarType.uint16 => _readValue(
        2,
        (offset) => _fileByteData.getUint16(offset, endian),
      ),
      PlyScalarType.int32 => _readValue(
        4,
        (offset) => _fileByteData.getInt32(offset, endian),
      ),
      PlyScalarType.uint32 => _readValue(
        4,
        (offset) => _fileByteData.getUint32(offset, endian),
      ),
      PlyScalarType.float32 || PlyScalarType.float64 => throw StateError(
        'Floating-point scalar types are not integer types.',
      ),
    };
  }

  static int _validateBodyStartOffset(int fileLength, int bodyStartOffset) {
    if (bodyStartOffset < 0 || bodyStartOffset > fileLength) {
      throw const CorruptedMeshFileFailure(
        reason: 'PLY body starts outside the file bytes',
      );
    }
    return bodyStartOffset;
  }

  double _readIntegerAsDouble(
    int byteCount,
    num Function(int offset) readValue,
  ) {
    return _readValue(byteCount, readValue).toDouble();
  }

  T _readValue<T>(int byteCount, T Function(int offset) readValue) {
    final valueOffset = _nextReadOffset;
    if (valueOffset < 0 ||
        valueOffset > _fileByteData.lengthInBytes - byteCount) {
      _throwUnexpectedEnd(valueOffset);
    }
    _nextReadOffset += byteCount;
    return readValue(valueOffset);
  }

  Never _throwUnexpectedEnd(int offset) {
    throw CorruptedMeshFileFailure(
      reason: 'PLY body ends early at byte $offset',
    );
  }

  Never _throwInvalidValue(String problem, int offset) {
    throw CorruptedMeshFileFailure(
      reason: 'PLY body: $problem near byte $offset',
    );
  }
}
