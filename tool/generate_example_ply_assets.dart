import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

final class _StlVertex {
  const _StlVertex(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;
}

final class _StlTriangle {
  const _StlTriangle({required this.vertexIndices, required this.centroidZ});

  final (int, int, int) vertexIndices;
  final double centroidZ;
}

final class _RgbColor {
  const _RgbColor(this.red, this.green, this.blue);

  final int red;
  final int green;
  final int blue;
}

Future<void> main() async {
  final packageRoot = File(Platform.script.toFilePath()).parent.parent;
  final inputPath = _path(
    packageRoot,
    'example',
    'assets',
    'ceramic-pot-100mm.stl',
  );
  final outputDirectory = Directory(_path(packageRoot, 'example', 'assets'));
  final stl = await _readBinaryStl(File(inputPath));

  await _writeVertexColorPly(
    File(_path(outputDirectory, 'ceramic-pot-100mm-vertex-colors.ply')),
    stl,
  );
  await _writeFaceColorPly(
    File(_path(outputDirectory, 'ceramic-pot-100mm-face-colors.ply')),
    stl,
  );

  stdout.writeln('Generated ${stl.triangles.length} triangles.');
}

String _path(Object parent, String child, [String? grandchild, String? next]) {
  var result = parent is Directory ? parent.path : parent.toString();
  result = '$result${Platform.pathSeparator}$child';
  if (grandchild != null) {
    result = '$result${Platform.pathSeparator}$grandchild';
  }
  if (next != null) {
    result = '$result${Platform.pathSeparator}$next';
  }
  return result;
}

Future<({List<_StlVertex> vertices, List<_StlTriangle> triangles})>
_readBinaryStl(File file) async {
  final bytes = await file.readAsBytes();
  if (bytes.length < 84) {
    throw FormatException('The STL file is shorter than its binary header.');
  }

  final data = ByteData.sublistView(bytes);
  final triangleCount = data.getUint32(80, Endian.little);
  final expectedLength = 84 + triangleCount * 50;
  if (bytes.length < expectedLength) {
    throw FormatException(
      'The STL file ends before all declared triangles are available.',
    );
  }

  final vertices = <_StlVertex>[];
  final vertexIndexByFloatBits = <(int, int, int), int>{};
  final triangles = <_StlTriangle>[];

  for (var triangleIndex = 0; triangleIndex < triangleCount; triangleIndex++) {
    final triangleOffset = 84 + triangleIndex * 50;
    final vertexIndices = <int>[];
    for (var cornerIndex = 0; cornerIndex < 3; cornerIndex++) {
      final vertexOffset = triangleOffset + 12 + cornerIndex * 12;
      final bits = (
        data.getUint32(vertexOffset, Endian.little),
        data.getUint32(vertexOffset + 4, Endian.little),
        data.getUint32(vertexOffset + 8, Endian.little),
      );
      final vertexIndex = vertexIndexByFloatBits.putIfAbsent(bits, () {
        vertices.add(
          _StlVertex(
            data.getFloat32(vertexOffset, Endian.little),
            data.getFloat32(vertexOffset + 4, Endian.little),
            data.getFloat32(vertexOffset + 8, Endian.little),
          ),
        );
        return vertices.length - 1;
      });
      vertexIndices.add(vertexIndex);
    }

    final firstVertex = vertices[vertexIndices[0]];
    final secondVertex = vertices[vertexIndices[1]];
    final thirdVertex = vertices[vertexIndices[2]];
    triangles.add(
      _StlTriangle(
        vertexIndices: (vertexIndices[0], vertexIndices[1], vertexIndices[2]),
        centroidZ: (firstVertex.z + secondVertex.z + thirdVertex.z) / 3,
      ),
    );
  }

  return (vertices: vertices, triangles: triangles);
}

Future<void> _writeVertexColorPly(
  File file,
  ({List<_StlVertex> vertices, List<_StlTriangle> triangles}) stl,
) async {
  final minimumZ = stl.vertices.map((vertex) => vertex.z).reduce(_min);
  final maximumZ = stl.vertices.map((vertex) => vertex.z).reduce(_max);
  final body = BytesBuilder(copy: false);

  for (final vertex in stl.vertices) {
    final color = _gradientColor(vertex.z, minimumZ, maximumZ);
    final record = ByteData(15)
      ..setFloat32(0, vertex.x, Endian.little)
      ..setFloat32(4, vertex.y, Endian.little)
      ..setFloat32(8, vertex.z, Endian.little)
      ..setUint8(12, color.red)
      ..setUint8(13, color.green)
      ..setUint8(14, color.blue);
    body.add(record.buffer.asUint8List());
  }

  for (final triangle in stl.triangles) {
    _addFaceRecord(body, triangle, null);
  }

  final header = _plyHeader(
    vertexCount: stl.vertices.length,
    faceCount: stl.triangles.length,
    vertexColors: true,
    faceColors: false,
  );
  await file.writeAsBytes(<int>[...utf8.encode(header), ...body.takeBytes()]);
}

Future<void> _writeFaceColorPly(
  File file,
  ({List<_StlVertex> vertices, List<_StlTriangle> triangles}) stl,
) async {
  final minimumZ = stl.vertices.map((vertex) => vertex.z).reduce(_min);
  final maximumZ = stl.vertices.map((vertex) => vertex.z).reduce(_max);
  final body = BytesBuilder(copy: false);

  for (final vertex in stl.vertices) {
    final record = ByteData(12)
      ..setFloat32(0, vertex.x, Endian.little)
      ..setFloat32(4, vertex.y, Endian.little)
      ..setFloat32(8, vertex.z, Endian.little);
    body.add(record.buffer.asUint8List());
  }

  for (final triangle in stl.triangles) {
    final color = _faceBandColor(triangle.centroidZ, minimumZ, maximumZ);
    _addFaceRecord(body, triangle, color);
  }

  final header = _plyHeader(
    vertexCount: stl.vertices.length,
    faceCount: stl.triangles.length,
    vertexColors: false,
    faceColors: true,
  );
  await file.writeAsBytes(<int>[...utf8.encode(header), ...body.takeBytes()]);
}

void _addFaceRecord(
  BytesBuilder body,
  _StlTriangle triangle,
  _RgbColor? color,
) {
  final record = ByteData(color == null ? 13 : 16)
    ..setUint8(0, 3)
    ..setInt32(1, triangle.vertexIndices.$1, Endian.little)
    ..setInt32(5, triangle.vertexIndices.$2, Endian.little)
    ..setInt32(9, triangle.vertexIndices.$3, Endian.little);
  if (color != null) {
    record
      ..setUint8(13, color.red)
      ..setUint8(14, color.green)
      ..setUint8(15, color.blue);
  }
  body.add(record.buffer.asUint8List());
}

String _plyHeader({
  required int vertexCount,
  required int faceCount,
  required bool vertexColors,
  required bool faceColors,
}) {
  final lines = <String>[
    'ply',
    'format binary_little_endian 1.0',
    'comment Generated from ceramic-pot-100mm.stl.',
    'element vertex $vertexCount',
    'property float x',
    'property float y',
    'property float z',
  ];
  if (vertexColors) {
    lines.addAll([
      'property uchar red',
      'property uchar green',
      'property uchar blue',
    ]);
  }
  lines.addAll([
    'element face $faceCount',
    'property list uchar int vertex_indices',
  ]);
  if (faceColors) {
    lines.addAll([
      'property uchar red',
      'property uchar green',
      'property uchar blue',
    ]);
  }
  return '${lines.join('\n')}\nend_header\n';
}

_RgbColor _gradientColor(double z, double minimumZ, double maximumZ) {
  final amount = _normalizedAmount(z, minimumZ, maximumZ);
  return _interpolateColor(
    const _RgbColor(0x2E, 0x6B, 0xD9),
    const _RgbColor(0xF2, 0x8C, 0x28),
    amount,
  );
}

_RgbColor _faceBandColor(double z, double minimumZ, double maximumZ) {
  final amount = _normalizedAmount(z, minimumZ, maximumZ);
  final palette = const [
    _RgbColor(0xE7, 0x4C, 0x3C),
    _RgbColor(0xF1, 0xC4, 0x0F),
    _RgbColor(0x2E, 0xCC, 0x71),
    _RgbColor(0x34, 0x98, 0xDB),
    _RgbColor(0x9B, 0x59, 0xB6),
    _RgbColor(0xEC, 0xF0, 0xF1),
  ];
  final band = (amount * palette.length).floor().clamp(0, palette.length - 1);
  return palette[band];
}

_RgbColor _interpolateColor(_RgbColor lower, _RgbColor upper, double amount) {
  return _RgbColor(
    _interpolateChannel(lower.red, upper.red, amount),
    _interpolateChannel(lower.green, upper.green, amount),
    _interpolateChannel(lower.blue, upper.blue, amount),
  );
}

int _interpolateChannel(int lower, int upper, double amount) {
  return (lower + (upper - lower) * amount).round().clamp(0, 255);
}

double _normalizedAmount(double value, double minimum, double maximum) {
  if (maximum <= minimum) {
    return 0;
  }
  return ((value - minimum) / (maximum - minimum)).clamp(0.0, 1.0);
}

double _min(double first, double second) => first < second ? first : second;

double _max(double first, double second) => first > second ? first : second;
