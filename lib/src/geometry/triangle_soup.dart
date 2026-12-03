import 'dart:typed_data';

final class TriangleSoup {
  TriangleSoup({
    required this.cornerPositions,
    this.discardedNonFiniteTriangleCount = 0,
  });

  static const int floatsPerTriangle = 9;

  final Float32List cornerPositions;
  final int discardedNonFiniteTriangleCount;

  int get triangleCount => cornerPositions.length ~/ floatsPerTriangle;
}
