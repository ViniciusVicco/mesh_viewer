import 'ply_scalar_type.dart';

/// Reads scalar values from a PLY element body.
abstract interface class PlyElementValueSource {
  /// Reads the next scalar as a double.
  double readScalarAsDouble(PlyScalarType valueType);

  /// Reads the next scalar as an integer.
  int readScalarAsInteger(PlyScalarType valueType);

  /// Number of unread bytes in the source body.
  int get remainingByteCount;
}
