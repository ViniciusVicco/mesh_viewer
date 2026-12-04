/// Scalar types supported by the PLY header format.
enum PlyScalarType {
  /// Signed 8-bit integer, using the legacy `char` name.
  int8(sizeInBytes: 1, legacyName: 'char', modernName: 'int8', isInteger: true),

  /// Unsigned 8-bit integer, using the legacy `uchar` name.
  uint8(
    sizeInBytes: 1,
    legacyName: 'uchar',
    modernName: 'uint8',
    isInteger: true,
  ),

  /// Signed 16-bit integer, using the legacy `short` name.
  int16(
    sizeInBytes: 2,
    legacyName: 'short',
    modernName: 'int16',
    isInteger: true,
  ),

  /// Unsigned 16-bit integer, using the legacy `ushort` name.
  uint16(
    sizeInBytes: 2,
    legacyName: 'ushort',
    modernName: 'uint16',
    isInteger: true,
  ),

  /// Signed 32-bit integer, using the legacy `int` name.
  int32(
    sizeInBytes: 4,
    legacyName: 'int',
    modernName: 'int32',
    isInteger: true,
  ),

  /// Unsigned 32-bit integer, using the legacy `uint` name.
  uint32(
    sizeInBytes: 4,
    legacyName: 'uint',
    modernName: 'uint32',
    isInteger: true,
  ),

  /// 32-bit floating-point value, using the legacy `float` name.
  float32(
    sizeInBytes: 4,
    legacyName: 'float',
    modernName: 'float32',
    isInteger: false,
  ),

  /// 64-bit floating-point value, using the legacy `double` name.
  float64(
    sizeInBytes: 8,
    legacyName: 'double',
    modernName: 'float64',
    isInteger: false,
  );

  /// Creates scalar metadata for a PLY property type.
  const PlyScalarType({
    required this.sizeInBytes,
    required this.legacyName,
    required this.modernName,
    required this.isInteger,
  });

  /// Number of bytes occupied by one value in a binary PLY record.
  final int sizeInBytes;

  /// Legacy PLY header spelling for this scalar type.
  final String legacyName;

  /// Modern PLY header spelling for this scalar type.
  final String modernName;

  /// Whether this scalar type represents an integer value.
  final bool isInteger;

  /// Finds the scalar type matching a legacy or modern header name.
  static PlyScalarType? fromHeaderName(String headerName) {
    for (final scalarType in values) {
      if (scalarType.legacyName == headerName ||
          scalarType.modernName == headerName) {
        return scalarType;
      }
    }
    return null;
  }
}
