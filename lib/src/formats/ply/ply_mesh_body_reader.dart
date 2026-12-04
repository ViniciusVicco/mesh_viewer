import 'dart:typed_data';

import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';
import 'package:mesh_viewer/src/formats/mesh_loading_limits.dart';

import 'ply_ascii_value_source.dart';
import 'ply_binary_value_source.dart';
import 'ply_element_value_source.dart';
import 'ply_header.dart';
import 'ply_polygon_fan_triangulator.dart';
import 'ply_property_roles.dart';
import 'ply_scalar_type.dart';

/// Contains the mesh arrays decoded from a PLY body.
final class PlyMeshBodyContents {
  /// Creates decoded PLY mesh body contents.
  const PlyMeshBodyContents({
    required this.vertexPositions,
    required this.triangleVertexIndices,
    required this.vertexNormals,
    required this.vertexColorsRgba,
    required this.triangleColorsRgba,
    required this.discardedTriangleCount,
  });

  /// Vertex positions as consecutive x, y, and z values.
  final Float32List vertexPositions;

  /// Vertex indexes as consecutive indexes for each triangle.
  final Uint32List triangleVertexIndices;

  /// Optional vertex normals as consecutive x, y, and z values.
  final Float32List? vertexNormals;

  /// Optional RGBA colors stored once for each vertex.
  final Uint8List? vertexColorsRgba;

  /// Optional RGBA colors stored once for each kept triangle.
  final Uint8List? triangleColorsRgba;

  /// Number of fan triangles discarded because a position was non-finite.
  final int discardedTriangleCount;
}

/// Reads vertex and face records from a parsed PLY body.
final class PlyMeshBodyReader {
  /// Creates a PLY mesh body reader.
  const PlyMeshBodyReader();

  /// Reads and triangulates the mesh body described by [header].
  PlyMeshBodyContents readMeshBody(
    Uint8List fileBytes,
    PlyHeader header,
    MeshLoadingLimits loadingLimits,
  ) {
    final vertexElementIndex = _findElementIndex(header.elements, 'vertex');
    final faceElementIndex = _findElementIndex(header.elements, 'face');
    if (vertexElementIndex == null || faceElementIndex == null) {
      throw const EmptyMeshFileFailure();
    }
    if (faceElementIndex < vertexElementIndex) {
      throw const CorruptedMeshFileFailure(
        reason: 'PLY face element appears before the vertex element',
      );
    }

    final vertexElement = header.elements[vertexElementIndex];
    final faceElement = header.elements[faceElementIndex];
    if (faceElement.count > loadingLimits.maximumTriangleCount) {
      throw MeshTriangleLimitExceededFailure(
        triangleCount: faceElement.count,
        maximumTriangleCount: loadingLimits.maximumTriangleCount,
      );
    }
    if (vertexElement.count > loadingLimits.maximumTriangleCount * 3) {
      throw const CorruptedMeshFileFailure(
        reason:
            'PLY vertex count is greater than three times the triangle limit',
      );
    }

    final remainingByteCount = fileBytes.length - header.bodyStartOffset;
    if (header.bodyStartOffset < 0 || remainingByteCount < 0) {
      throw const CorruptedMeshFileFailure(
        reason: 'PLY body starts outside the file bytes',
      );
    }
    if (header.bodyEncoding != PlyBodyEncoding.ascii) {
      _validateMinimumBodyByteCount(
        header,
        remainingByteCount: remainingByteCount,
      );
    }

    final vertexPropertyRoles = PlyVertexPropertyRoles.resolveFromVertexElement(
      vertexElement,
    );
    final facePropertyRoles = PlyFacePropertyRoles.resolveFromFaceElement(
      faceElement,
    );
    final elementValueSource = _createElementValueSource(fileBytes, header);

    final vertexPositions = Float32List(vertexElement.count * 3);
    final vertexNormals = vertexPropertyRoles.hasNormals
        ? Float32List(vertexElement.count * 3)
        : null;
    final vertexColorsRgba = vertexPropertyRoles.colorPropertyIndices == null
        ? null
        : Uint8List(vertexElement.count * 4);
    final vertexIsFinite = Uint8List(vertexElement.count);

    Uint32List polygonCornerIndices = Uint32List(0);
    var triangleVertexIndices = Uint32List(faceElement.count * 3);
    var triangleColorsRgba = facePropertyRoles.colorPropertyIndices == null
        ? null
        : Uint8List(faceElement.count * 4);
    var keptTriangleCount = 0;
    var discardedTriangleCount = 0;

    final polygonFanTriangulator = const PlyPolygonFanTriangulator();
    for (
      var elementIndex = 0;
      elementIndex < header.elements.length;
      elementIndex++
    ) {
      final element = header.elements[elementIndex];
      if (elementIndex == vertexElementIndex) {
        _readVertexElement(
          element,
          vertexPropertyRoles,
          elementValueSource,
          vertexPositions,
          vertexNormals,
          vertexColorsRgba,
          vertexIsFinite,
        );
      } else if (elementIndex == faceElementIndex) {
        for (var faceIndex = 0; faceIndex < element.count; faceIndex++) {
          var faceColorRed = 0;
          var faceColorGreen = 0;
          var faceColorBlue = 0;
          var faceColorAlpha = 255;
          var polygonCornerCount = 0;

          for (
            var propertyIndex = 0;
            propertyIndex < element.properties.length;
            propertyIndex++
          ) {
            final property = element.properties[propertyIndex];
            if (property is PlyScalarPropertyDefinition) {
              final scalarValue = elementValueSource.readScalarAsDouble(
                property.valueType,
              );
              final colorPropertyIndices =
                  facePropertyRoles.colorPropertyIndices;
              if (colorPropertyIndices != null) {
                if (propertyIndex == colorPropertyIndices.redPropertyIndex) {
                  faceColorRed =
                      PlyColorChannelConverter.convertColorValueToByte(
                        scalarValue,
                        property.valueType,
                      );
                } else if (propertyIndex ==
                    colorPropertyIndices.greenPropertyIndex) {
                  faceColorGreen =
                      PlyColorChannelConverter.convertColorValueToByte(
                        scalarValue,
                        property.valueType,
                      );
                } else if (propertyIndex ==
                    colorPropertyIndices.bluePropertyIndex) {
                  faceColorBlue =
                      PlyColorChannelConverter.convertColorValueToByte(
                        scalarValue,
                        property.valueType,
                      );
                } else if (propertyIndex ==
                    colorPropertyIndices.alphaPropertyIndex) {
                  faceColorAlpha =
                      PlyColorChannelConverter.convertColorValueToByte(
                        scalarValue,
                        property.valueType,
                      );
                }
              }
            } else {
              final listProperty = property as PlyListPropertyDefinition;
              final listValueCount = _readListValueCount(
                elementValueSource,
                listProperty.countType,
                element.name,
              );
              if (propertyIndex ==
                  facePropertyRoles.vertexIndicesPropertyIndex) {
                _validateListCountAgainstRemainingBody(
                  listValueCount,
                  listProperty.itemType,
                  elementValueSource,
                  header.bodyEncoding,
                  element.name,
                );
                final fanTriangleCount = listValueCount < 3
                    ? 0
                    : listValueCount - 2;
                if (fanTriangleCount > loadingLimits.maximumTriangleCount) {
                  throw MeshTriangleLimitExceededFailure(
                    triangleCount: fanTriangleCount,
                    maximumTriangleCount: loadingLimits.maximumTriangleCount,
                  );
                }
                if (listValueCount > polygonCornerIndices.length) {
                  polygonCornerIndices = Uint32List(listValueCount);
                }
                polygonCornerCount = listValueCount;
                for (
                  var cornerIndex = 0;
                  cornerIndex < listValueCount;
                  cornerIndex++
                ) {
                  final vertexIndex = elementValueSource.readScalarAsInteger(
                    listProperty.itemType,
                  );
                  if (vertexIndex < 0 || vertexIndex >= vertexElement.count) {
                    throw CorruptedMeshFileFailure(
                      reason:
                          'PLY face index $vertexIndex is outside vertex count '
                          '${vertexElement.count}',
                    );
                  }
                  polygonCornerIndices[cornerIndex] = vertexIndex;
                }
              } else {
                _discardListValues(
                  listValueCount,
                  listProperty.itemType,
                  elementValueSource,
                  element.name,
                );
              }
            }
          }

          if (polygonCornerCount < 3) continue;
          polygonFanTriangulator.appendFanTriangles(
            polygonCornerIndices,
            polygonCornerCount,
            (firstVertexIndex, secondVertexIndex, thirdVertexIndex) {
              if (vertexIsFinite[firstVertexIndex] == 0 ||
                  vertexIsFinite[secondVertexIndex] == 0 ||
                  vertexIsFinite[thirdVertexIndex] == 0) {
                discardedTriangleCount++;
                return;
              }
              keptTriangleCount++;
              if (keptTriangleCount > loadingLimits.maximumTriangleCount) {
                throw MeshTriangleLimitExceededFailure(
                  triangleCount: keptTriangleCount,
                  maximumTriangleCount: loadingLimits.maximumTriangleCount,
                );
              }
              final triangleOffset = (keptTriangleCount - 1) * 3;
              if (triangleOffset + 2 >= triangleVertexIndices.length) {
                triangleVertexIndices = _growTriangleIndexStorage(
                  triangleVertexIndices,
                );
              }
              triangleVertexIndices[triangleOffset] = firstVertexIndex;
              triangleVertexIndices[triangleOffset + 1] = secondVertexIndex;
              triangleVertexIndices[triangleOffset + 2] = thirdVertexIndex;

              final colorStorage = triangleColorsRgba;
              final colorPropertyIndices =
                  facePropertyRoles.colorPropertyIndices;
              if (colorStorage != null && colorPropertyIndices != null) {
                final colorOffset = (keptTriangleCount - 1) * 4;
                if (colorOffset + 3 >= colorStorage.length) {
                  triangleColorsRgba = _growTriangleColorStorage(colorStorage);
                }
                final grownColorStorage = triangleColorsRgba!;
                grownColorStorage[colorOffset] = faceColorRed;
                grownColorStorage[colorOffset + 1] = faceColorGreen;
                grownColorStorage[colorOffset + 2] = faceColorBlue;
                grownColorStorage[colorOffset + 3] = faceColorAlpha;
              }
            },
          );
        }
      } else {
        _discardElementRecords(element, elementValueSource);
      }
    }

    if (keptTriangleCount == 0) {
      throw const EmptyMeshFileFailure();
    }

    return PlyMeshBodyContents(
      vertexPositions: vertexPositions,
      triangleVertexIndices: Uint32List.sublistView(
        triangleVertexIndices,
        0,
        keptTriangleCount * 3,
      ),
      vertexNormals: vertexNormals,
      vertexColorsRgba: vertexColorsRgba,
      triangleColorsRgba: triangleColorsRgba == null
          ? null
          : Uint8List.sublistView(
              triangleColorsRgba!,
              0,
              keptTriangleCount * 4,
            ),
      discardedTriangleCount: discardedTriangleCount,
    );
  }

  static int? _findElementIndex(
    List<PlyElementDefinition> elements,
    String elementName,
  ) {
    for (var index = 0; index < elements.length; index++) {
      if (elements[index].name == elementName) return index;
    }
    return null;
  }

  static PlyElementValueSource _createElementValueSource(
    Uint8List fileBytes,
    PlyHeader header,
  ) {
    return switch (header.bodyEncoding) {
      PlyBodyEncoding.ascii => PlyAsciiValueSource(
        fileBytes,
        bodyStartOffset: header.bodyStartOffset,
      ),
      PlyBodyEncoding.binaryLittleEndian => PlyBinaryValueSource(
        fileBytes,
        bodyStartOffset: header.bodyStartOffset,
        endian: Endian.little,
      ),
      PlyBodyEncoding.binaryBigEndian => PlyBinaryValueSource(
        fileBytes,
        bodyStartOffset: header.bodyStartOffset,
        endian: Endian.big,
      ),
    };
  }

  static void _validateMinimumBodyByteCount(
    PlyHeader header, {
    required int remainingByteCount,
  }) {
    var minimumBinaryByteCount = 0;
    for (final element in header.elements) {
      minimumBinaryByteCount +=
          element.count * element.minimumBinaryRecordSizeInBytes;
    }
    if (minimumBinaryByteCount > remainingByteCount) {
      throw const CorruptedMeshFileFailure(
        reason: 'PLY binary body is shorter than its minimum record size',
      );
    }
  }

  static void _readVertexElement(
    PlyElementDefinition vertexElement,
    PlyVertexPropertyRoles vertexPropertyRoles,
    PlyElementValueSource elementValueSource,
    Float32List vertexPositions,
    Float32List? vertexNormals,
    Uint8List? vertexColorsRgba,
    Uint8List vertexIsFinite,
  ) {
    for (
      var vertexIndex = 0;
      vertexIndex < vertexElement.count;
      vertexIndex++
    ) {
      var positionX = 0.0;
      var positionY = 0.0;
      var positionZ = 0.0;
      var normalX = 0.0;
      var normalY = 0.0;
      var normalZ = 0.0;
      var colorRed = 0;
      var colorGreen = 0;
      var colorBlue = 0;
      var colorAlpha = 255;

      for (
        var propertyIndex = 0;
        propertyIndex < vertexElement.properties.length;
        propertyIndex++
      ) {
        final property = vertexElement.properties[propertyIndex];
        if (property is PlyScalarPropertyDefinition) {
          final scalarValue = elementValueSource.readScalarAsDouble(
            property.valueType,
          );
          if (propertyIndex == vertexPropertyRoles.xPropertyIndex) {
            positionX = scalarValue;
          } else if (propertyIndex == vertexPropertyRoles.yPropertyIndex) {
            positionY = scalarValue;
          } else if (propertyIndex == vertexPropertyRoles.zPropertyIndex) {
            positionZ = scalarValue;
          } else if (propertyIndex ==
              vertexPropertyRoles.normalXPropertyIndex) {
            normalX = scalarValue;
          } else if (propertyIndex ==
              vertexPropertyRoles.normalYPropertyIndex) {
            normalY = scalarValue;
          } else if (propertyIndex ==
              vertexPropertyRoles.normalZPropertyIndex) {
            normalZ = scalarValue;
          } else {
            final colorPropertyIndices =
                vertexPropertyRoles.colorPropertyIndices;
            if (colorPropertyIndices != null) {
              if (propertyIndex == colorPropertyIndices.redPropertyIndex) {
                colorRed = PlyColorChannelConverter.convertColorValueToByte(
                  scalarValue,
                  property.valueType,
                );
              } else if (propertyIndex ==
                  colorPropertyIndices.greenPropertyIndex) {
                colorGreen = PlyColorChannelConverter.convertColorValueToByte(
                  scalarValue,
                  property.valueType,
                );
              } else if (propertyIndex ==
                  colorPropertyIndices.bluePropertyIndex) {
                colorBlue = PlyColorChannelConverter.convertColorValueToByte(
                  scalarValue,
                  property.valueType,
                );
              } else if (propertyIndex ==
                  colorPropertyIndices.alphaPropertyIndex) {
                colorAlpha = PlyColorChannelConverter.convertColorValueToByte(
                  scalarValue,
                  property.valueType,
                );
              }
            }
          }
        } else {
          final listProperty = property as PlyListPropertyDefinition;
          final listValueCount = _readListValueCount(
            elementValueSource,
            listProperty.countType,
            vertexElement.name,
          );
          _discardListValues(
            listValueCount,
            listProperty.itemType,
            elementValueSource,
            vertexElement.name,
          );
        }
      }

      final positionOffset = vertexIndex * 3;
      vertexPositions[positionOffset] = positionX;
      vertexPositions[positionOffset + 1] = positionY;
      vertexPositions[positionOffset + 2] = positionZ;
      vertexIsFinite[vertexIndex] =
          vertexPositions[positionOffset].isFinite &&
              vertexPositions[positionOffset + 1].isFinite &&
              vertexPositions[positionOffset + 2].isFinite
          ? 1
          : 0;

      if (vertexNormals != null) {
        vertexNormals[positionOffset] = normalX;
        vertexNormals[positionOffset + 1] = normalY;
        vertexNormals[positionOffset + 2] = normalZ;
      }
      if (vertexColorsRgba != null) {
        final colorOffset = vertexIndex * 4;
        vertexColorsRgba[colorOffset] = colorRed;
        vertexColorsRgba[colorOffset + 1] = colorGreen;
        vertexColorsRgba[colorOffset + 2] = colorBlue;
        vertexColorsRgba[colorOffset + 3] = colorAlpha;
      }
    }
  }

  static int _readListValueCount(
    PlyElementValueSource elementValueSource,
    PlyScalarType countType,
    String elementName,
  ) {
    final listValueCount = elementValueSource.readScalarAsInteger(countType);
    if (listValueCount < 0) {
      throw CorruptedMeshFileFailure(
        reason: 'PLY $elementName list has a negative item count',
      );
    }
    return listValueCount;
  }

  static void _validateListCountAgainstRemainingBody(
    int listValueCount,
    PlyScalarType itemType,
    PlyElementValueSource elementValueSource,
    PlyBodyEncoding bodyEncoding,
    String elementName,
  ) {
    final remainingByteCount = elementValueSource.remainingByteCount;
    final maximumAvailableItemCount = remainingByteCount < 0
        ? 0
        : switch (bodyEncoding) {
            PlyBodyEncoding.ascii => remainingByteCount,
            PlyBodyEncoding.binaryLittleEndian ||
            PlyBodyEncoding.binaryBigEndian =>
              remainingByteCount ~/ itemType.sizeInBytes,
          };
    if (listValueCount > maximumAvailableItemCount) {
      throw CorruptedMeshFileFailure(
        reason: 'PLY $elementName list has more items than the remaining body',
      );
    }
  }

  static void _discardListValues(
    int listValueCount,
    PlyScalarType itemType,
    PlyElementValueSource elementValueSource,
    String elementName,
  ) {
    for (var itemIndex = 0; itemIndex < listValueCount; itemIndex++) {
      elementValueSource.readScalarAsDouble(itemType);
    }
  }

  static void _discardElementRecords(
    PlyElementDefinition element,
    PlyElementValueSource elementValueSource,
  ) {
    for (var recordIndex = 0; recordIndex < element.count; recordIndex++) {
      for (final property in element.properties) {
        if (property is PlyScalarPropertyDefinition) {
          elementValueSource.readScalarAsDouble(property.valueType);
        } else {
          final listProperty = property as PlyListPropertyDefinition;
          final listValueCount = _readListValueCount(
            elementValueSource,
            listProperty.countType,
            element.name,
          );
          _discardListValues(
            listValueCount,
            listProperty.itemType,
            elementValueSource,
            element.name,
          );
        }
      }
    }
  }

  static Uint32List _growTriangleIndexStorage(Uint32List currentStorage) {
    final grownStorageLength = currentStorage.length == 0
        ? 3
        : currentStorage.length * 2;
    final grownStorage = Uint32List(grownStorageLength);
    grownStorage.setRange(0, currentStorage.length, currentStorage);
    return grownStorage;
  }

  static Uint8List _growTriangleColorStorage(Uint8List currentStorage) {
    final grownStorageLength = currentStorage.length == 0
        ? 4
        : currentStorage.length * 2;
    final grownStorage = Uint8List(grownStorageLength);
    grownStorage.setRange(0, currentStorage.length, currentStorage);
    return grownStorage;
  }
}
