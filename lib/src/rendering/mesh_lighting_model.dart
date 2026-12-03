abstract final class MeshLightingModel {
  static const double ambientStrength = 0.25;
  static const double diffuseStrength = 0.75;
  static const double specularStrength = 0.2;
  static const double specularShininess = 32;

  static double diffuseLightFactor(double clampedNormalDotLight) {
    return ambientStrength + diffuseStrength * clampedNormalDotLight;
  }

  static double specularLightTerm(double clampedNormalDotLight) {
    var power = clampedNormalDotLight * clampedNormalDotLight;
    power *= power;
    power *= power;
    power *= power;
    power *= power;
    return specularStrength * power;
  }

  static double litColorChannel({
    required double baseColorChannel,
    required double normalDotLight,
  }) {
    final clampedNormalDotLight = normalDotLight < 0 ? 0.0 : normalDotLight;
    final litValue =
        baseColorChannel * diffuseLightFactor(clampedNormalDotLight) +
        specularLightTerm(clampedNormalDotLight);
    return litValue.clamp(0.0, 1.0).toDouble();
  }
}
