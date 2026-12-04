import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';

import 'ply_header.dart';
import 'ply_scalar_type.dart';

/// Stores the property indexes used to read an RGBA color.
final class PlyColorPropertyIndices {
  /// Creates indexes for the red, green, blue, and optional alpha channels.
  const PlyColorPropertyIndices({
    required this.redPropertyIndex,
    required this.greenPropertyIndex,
    required this.bluePropertyIndex,
    this.alphaPropertyIndex,
  });

  /// Index of the red color property in the element properties.
  final int redPropertyIndex;

  /// Index of the green color property in the element properties.
  final int greenPropertyIndex;

  /// Index of the blue color property in the element properties.
  final int bluePropertyIndex;

  /// Index of the optional alpha color property in the element properties.
  final int? alphaPropertyIndex;
}

/// Stores the property indexes used to read vertex data.
final class PlyVertexPropertyRoles {
  /// Creates property roles for a vertex element.
  const PlyVertexPropertyRoles({
    required this.xPropertyIndex,
    required this.yPropertyIndex,
    required this.zPropertyIndex,
    this.normalXPropertyIndex,
    this.normalYPropertyIndex,
    this.normalZPropertyIndex,
    this.colorPropertyIndices,
  });

  /// Index of the x-coordinate property in the vertex element.
  final int xPropertyIndex;

  /// Index of the y-coordinate property in the vertex element.
  final int yPropertyIndex;

  /// Index of the z-coordinate property in the vertex element.
  final int zPropertyIndex;

  /// Index of the optional x component of a vertex normal.
  final int? normalXPropertyIndex;

  /// Index of the optional y component of a vertex normal.
  final int? normalYPropertyIndex;

  /// Index of the optional z component of a vertex normal.
  final int? normalZPropertyIndex;

  /// Indexes of the optional vertex color channels.
  final PlyColorPropertyIndices? colorPropertyIndices;

  /// Whether all three vertex normal properties are available.
  bool get hasNormals =>
      normalXPropertyIndex != null &&
      normalYPropertyIndex != null &&
      normalZPropertyIndex != null;

  /// Resolves vertex roles from the properties declared by [vertexElement].
  static PlyVertexPropertyRoles resolveFromVertexElement(
    PlyElementDefinition vertexElement,
  ) {
    final xPropertyIndex = _findRequiredScalarPropertyIndex(
      vertexElement,
      'x',
      roleDescription: 'x position',
    );
    final yPropertyIndex = _findRequiredScalarPropertyIndex(
      vertexElement,
      'y',
      roleDescription: 'y position',
    );
    final zPropertyIndex = _findRequiredScalarPropertyIndex(
      vertexElement,
      'z',
      roleDescription: 'z position',
    );

    final normalXPropertyIndex = _findOptionalScalarPropertyIndex(
      vertexElement,
      'nx',
      roleDescription: 'x normal',
    );
    final normalYPropertyIndex = _findOptionalScalarPropertyIndex(
      vertexElement,
      'ny',
      roleDescription: 'y normal',
    );
    final normalZPropertyIndex = _findOptionalScalarPropertyIndex(
      vertexElement,
      'nz',
      roleDescription: 'z normal',
    );

    final hasNormals =
        normalXPropertyIndex != null &&
        normalYPropertyIndex != null &&
        normalZPropertyIndex != null;
    return PlyVertexPropertyRoles(
      xPropertyIndex: xPropertyIndex,
      yPropertyIndex: yPropertyIndex,
      zPropertyIndex: zPropertyIndex,
      normalXPropertyIndex: hasNormals ? normalXPropertyIndex : null,
      normalYPropertyIndex: hasNormals ? normalYPropertyIndex : null,
      normalZPropertyIndex: hasNormals ? normalZPropertyIndex : null,
      colorPropertyIndices: _resolvePlyColorPropertyIndices(vertexElement),
    );
  }

  static int _findRequiredScalarPropertyIndex(
    PlyElementDefinition element,
    String propertyName, {
    required String roleDescription,
  }) {
    for (
      var propertyIndex = 0;
      propertyIndex < element.properties.length;
      propertyIndex++
    ) {
      final property = element.properties[propertyIndex];
      if (property.name != propertyName) continue;
      if (property is! PlyScalarPropertyDefinition) {
        _throwInvalidProperty(
          '${element.name} property "$propertyName" must be a scalar for '
          '$roleDescription',
        );
      }
      return propertyIndex;
    }
    _throwInvalidProperty(
      '${element.name} element is missing required scalar property '
      '"$propertyName" for $roleDescription',
    );
  }

  static int? _findOptionalScalarPropertyIndex(
    PlyElementDefinition element,
    String propertyName, {
    required String roleDescription,
  }) {
    for (
      var propertyIndex = 0;
      propertyIndex < element.properties.length;
      propertyIndex++
    ) {
      final property = element.properties[propertyIndex];
      if (property.name != propertyName) continue;
      if (property is! PlyScalarPropertyDefinition) {
        _throwInvalidProperty(
          '${element.name} property "$propertyName" must be a scalar for '
          '$roleDescription',
        );
      }
      return propertyIndex;
    }
    return null;
  }

  static Never _throwInvalidProperty(String reason) {
    throw CorruptedMeshFileFailure(reason: reason);
  }
}

/// Stores the property indexes used to read face data.
final class PlyFacePropertyRoles {
  /// Creates property roles for a face element.
  const PlyFacePropertyRoles({
    required this.vertexIndicesPropertyIndex,
    this.colorPropertyIndices,
  });

  /// Index of the list property containing face vertex indexes.
  final int vertexIndicesPropertyIndex;

  /// Indexes of the optional face color channels.
  final PlyColorPropertyIndices? colorPropertyIndices;

  /// Resolves face roles from the properties declared by [faceElement].
  static PlyFacePropertyRoles resolveFromFaceElement(
    PlyElementDefinition faceElement,
  ) {
    int? vertexIndicesPropertyIndex;
    for (
      var propertyIndex = 0;
      propertyIndex < faceElement.properties.length;
      propertyIndex++
    ) {
      final property = faceElement.properties[propertyIndex];
      if (property.name != 'vertex_indices' &&
          property.name != 'vertex_index') {
        continue;
      }
      if (property is! PlyListPropertyDefinition) {
        _throwInvalidFaceProperty(
          '${faceElement.name} property "${property.name}" must be a list '
          'of vertex indexes',
        );
      }
      if (!property.itemType.isInteger) {
        _throwInvalidFaceProperty(
          '${faceElement.name} property "${property.name}" must use an '
          'integer item type for vertex indexes',
        );
      }
      vertexIndicesPropertyIndex ??= propertyIndex;
    }

    if (vertexIndicesPropertyIndex == null) {
      _throwInvalidFaceProperty(
        '${faceElement.name} element is missing "vertex_indices" or '
        '"vertex_index"',
      );
    }

    return PlyFacePropertyRoles(
      vertexIndicesPropertyIndex: vertexIndicesPropertyIndex,
      colorPropertyIndices: _resolvePlyColorPropertyIndices(faceElement),
    );
  }

  static Never _throwInvalidFaceProperty(String reason) {
    throw CorruptedMeshFileFailure(reason: reason);
  }
}

/// Converts supported PLY color channel values into 8-bit channel values.
abstract final class PlyColorChannelConverter {
  /// Whether [valueType] can represent a color channel.
  static bool canConvertColorValueType(PlyScalarType valueType) {
    return switch (valueType) {
      PlyScalarType.uint8 ||
      PlyScalarType.uint16 ||
      PlyScalarType.float32 ||
      PlyScalarType.float64 => true,
      _ => false,
    };
  }

  /// Converts one PLY color channel value into an integer from 0 through 255.
  static int convertColorValueToByte(double value, PlyScalarType valueType) {
    return switch (valueType) {
      PlyScalarType.uint8 => value.toInt(),
      PlyScalarType.uint16 => value ~/ 257,
      PlyScalarType.float32 || PlyScalarType.float64 =>
        !value.isFinite ? 0 : (value.clamp(0, 1) * 255).round(),
      _ => throw ArgumentError.value(
        valueType,
        'valueType',
        'the scalar type cannot represent a PLY color channel',
      ),
    };
  }
}

PlyColorPropertyIndices? _resolvePlyColorPropertyIndices(
  PlyElementDefinition element,
) {
  final redPropertyIndex = _findPlyScalarColorPropertyIndex(element, const [
    'red',
    'r',
    'diffuse_red',
  ]);
  final greenPropertyIndex = _findPlyScalarColorPropertyIndex(element, const [
    'green',
    'g',
    'diffuse_green',
  ]);
  final bluePropertyIndex = _findPlyScalarColorPropertyIndex(element, const [
    'blue',
    'b',
    'diffuse_blue',
  ]);
  if (redPropertyIndex == null ||
      greenPropertyIndex == null ||
      bluePropertyIndex == null) {
    return null;
  }

  final redType =
      (element.properties[redPropertyIndex] as PlyScalarPropertyDefinition)
          .valueType;
  final greenType =
      (element.properties[greenPropertyIndex] as PlyScalarPropertyDefinition)
          .valueType;
  final blueType =
      (element.properties[bluePropertyIndex] as PlyScalarPropertyDefinition)
          .valueType;
  if (!PlyColorChannelConverter.canConvertColorValueType(redType) ||
      !PlyColorChannelConverter.canConvertColorValueType(greenType) ||
      !PlyColorChannelConverter.canConvertColorValueType(blueType)) {
    return null;
  }

  final alphaPropertyIndex = _findPlyScalarColorPropertyIndex(element, const [
    'alpha',
    'a',
    'diffuse_alpha',
  ], requireConvertibleType: true);
  return PlyColorPropertyIndices(
    redPropertyIndex: redPropertyIndex,
    greenPropertyIndex: greenPropertyIndex,
    bluePropertyIndex: bluePropertyIndex,
    alphaPropertyIndex: alphaPropertyIndex,
  );
}

int? _findPlyScalarColorPropertyIndex(
  PlyElementDefinition element,
  List<String> propertyNameAliases, {
  bool requireConvertibleType = false,
}) {
  for (
    var propertyIndex = 0;
    propertyIndex < element.properties.length;
    propertyIndex++
  ) {
    final property = element.properties[propertyIndex];
    if (!propertyNameAliases.contains(property.name)) continue;
    if (property is! PlyScalarPropertyDefinition) continue;
    if (requireConvertibleType &&
        !PlyColorChannelConverter.canConvertColorValueType(
          property.valueType,
        )) {
      continue;
    }
    return propertyIndex;
  }
  return null;
}
