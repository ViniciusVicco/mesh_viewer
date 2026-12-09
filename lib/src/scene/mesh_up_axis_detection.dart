import 'package:mesh_viewer/src/scene/mesh_up_axis.dart';

/// Result of guessing which file axis points up from the mesh's flat base.
///
/// The detector creates instances of this class. Apps normally read them from
/// [MeshViewerDelegate.onUpAxisDetected] or
/// [MeshViewerLoadedInformation.upAxisDetection].
final class MeshUpAxisDetection {
  /// Creates a detection result.
  ///
  /// Meant for the detector. [detectedUpAxis] must be [MeshUpAxis.y] or
  /// [MeshUpAxis.z], never [MeshUpAxis.automatic].
  const MeshUpAxisDetection({
    required this.detectedUpAxis,
    required this.confidence,
    required this.isConfident,
  });

  /// Result used when nothing could be detected: `y`, no confidence.
  static const MeshUpAxisDetection notDetected = MeshUpAxisDetection(
    detectedUpAxis: MeshUpAxis.y,
    confidence: 0,
    isConfident: false,
  );

  /// File axis with the largest flat base. Always [MeshUpAxis.y] or
  /// [MeshUpAxis.z], never [MeshUpAxis.automatic].
  final MeshUpAxis detectedUpAxis;

  /// How much larger the winning flat base is than the other one, from 0 to 1.
  final double confidence;

  /// Whether the detection is reliable enough to override the default axis.
  final bool isConfident;

  @override
  bool operator ==(Object other) =>
      other is MeshUpAxisDetection &&
      other.detectedUpAxis == detectedUpAxis &&
      other.confidence == confidence &&
      other.isConfident == isConfident;

  @override
  int get hashCode => Object.hash(detectedUpAxis, confidence, isConfident);

  @override
  String toString() =>
      'MeshUpAxisDetection(detectedUpAxis: $detectedUpAxis, '
      'confidence: $confidence, isConfident: $isConfident)';
}
