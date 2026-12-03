import 'dart:math';

final class OrbitCameraFraming {
  const OrbitCameraFraming({this.verticalFieldOfViewDegrees = 30});

  final double verticalFieldOfViewDegrees;

  double get verticalFieldOfViewRadians =>
      verticalFieldOfViewDegrees * pi / 180;

  double horizontalFieldOfViewRadiansForAspectRatio(
    double viewportAspectRatio,
  ) {
    return 2 * atan(tan(verticalFieldOfViewRadians / 2) * viewportAspectRatio);
  }

  double framingDistanceForBoundingSphere({
    required double boundingSphereRadius,
    required double viewportAspectRatio,
  }) {
    final limitingFieldOfViewRadians = min(
      verticalFieldOfViewRadians,
      horizontalFieldOfViewRadiansForAspectRatio(viewportAspectRatio),
    );
    return boundingSphereRadius / sin(limitingFieldOfViewRadians / 2);
  }
}
