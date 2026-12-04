import 'ply_scalar_type.dart';

/// Encoding used for the data body after a PLY header.
enum PlyBodyEncoding {
  /// Whitespace-delimited text records.
  ascii,

  /// Binary records with little-endian numeric values.
  binaryLittleEndian,

  /// Binary records with big-endian numeric values.
  binaryBigEndian,
}

/// Describes one property in a PLY element record.
sealed class PlyPropertyDefinition {
  /// Creates a property definition.
  const PlyPropertyDefinition();

  /// Property name declared in the PLY header.
  String get name;
}

/// Describes a fixed-size scalar property in a PLY element record.
final class PlyScalarPropertyDefinition extends PlyPropertyDefinition {
  /// Creates a scalar property definition.
  const PlyScalarPropertyDefinition({
    required this.name,
    required this.valueType,
  });

  /// Property name declared in the PLY header.
  @override
  final String name;

  /// Scalar type used to encode the property value.
  final PlyScalarType valueType;
}

/// Describes a variable-length list property in a PLY element record.
final class PlyListPropertyDefinition extends PlyPropertyDefinition {
  /// Creates a list property definition with an integer count type.
  PlyListPropertyDefinition({
    required this.name,
    required PlyScalarType countType,
    required this.itemType,
  }) : countType = _validateCountType(countType);

  /// Property name declared in the PLY header.
  @override
  final String name;

  /// Integer scalar type used to encode the list item count.
  final PlyScalarType countType;

  /// Scalar type used to encode each list item.
  final PlyScalarType itemType;

  static PlyScalarType _validateCountType(PlyScalarType countType) {
    if (!countType.isInteger) {
      throw ArgumentError.value(
        countType,
        'countType',
        'must be an integer scalar type',
      );
    }
    return countType;
  }
}

/// Describes the records and properties declared for one PLY element.
final class PlyElementDefinition {
  /// Creates an element definition with immutable property-list storage.
  PlyElementDefinition({
    required this.name,
    required this.count,
    required List<PlyPropertyDefinition> properties,
  }) : properties = List.unmodifiable(properties);

  /// Element name declared in the PLY header.
  final String name;

  /// Number of records declared for this element.
  final int count;

  /// Properties present in each element record.
  final List<PlyPropertyDefinition> properties;

  /// Minimum binary record size, excluding variable list item payloads.
  int get minimumBinaryRecordSizeInBytes {
    var minimumSizeInBytes = 0;
    for (final property in properties) {
      minimumSizeInBytes += switch (property) {
        PlyScalarPropertyDefinition(:final valueType) => valueType.sizeInBytes,
        PlyListPropertyDefinition(:final countType) => countType.sizeInBytes,
      };
    }
    return minimumSizeInBytes;
  }
}

/// Describes a parsed PLY header and the start of its data body.
final class PlyHeader {
  /// Creates a header with immutable element-list storage.
  PlyHeader({
    required this.bodyEncoding,
    required List<PlyElementDefinition> elements,
    required this.bodyStartOffset,
  }) : elements = List.unmodifiable(elements);

  /// Encoding used for the PLY data body.
  final PlyBodyEncoding bodyEncoding;

  /// Elements declared by the PLY header.
  final List<PlyElementDefinition> elements;

  /// Absolute byte offset of the first byte after `end_header`.
  final int bodyStartOffset;
}
