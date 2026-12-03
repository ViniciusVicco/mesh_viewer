import 'dart:math';

final class OrbitCameraInertiaSimulation {
  OrbitCameraInertiaSimulation({
    required double initialThetaVelocityDegreesPerSecond,
    required double initialPhiVelocityDegreesPerSecond,
    this.decayTimeConstantInSeconds = 0.25,
    this.stopVelocityDegreesPerSecond = 1,
  }) : thetaVelocityDegreesPerSecond = initialThetaVelocityDegreesPerSecond,
       phiVelocityDegreesPerSecond = initialPhiVelocityDegreesPerSecond;

  final double decayTimeConstantInSeconds;
  final double stopVelocityDegreesPerSecond;
  double thetaVelocityDegreesPerSecond;
  double phiVelocityDegreesPerSecond;

  bool get hasStopped {
    final speed = sqrt(
      thetaVelocityDegreesPerSecond * thetaVelocityDegreesPerSecond +
          phiVelocityDegreesPerSecond * phiVelocityDegreesPerSecond,
    );
    return speed < stopVelocityDegreesPerSecond;
  }

  ({double thetaDeltaDegrees, double phiDeltaDegrees}) advanceBy(
    Duration elapsedSinceLastTick,
  ) {
    if (hasStopped || elapsedSinceLastTick <= Duration.zero) {
      return (thetaDeltaDegrees: 0, phiDeltaDegrees: 0);
    }
    final elapsedSeconds = elapsedSinceLastTick.inMicroseconds / 1e6;
    final velocityDecayFactor = exp(
      -elapsedSeconds / decayTimeConstantInSeconds,
    );
    final travelledFraction =
        decayTimeConstantInSeconds * (1 - velocityDecayFactor);
    final thetaDeltaDegrees = thetaVelocityDegreesPerSecond * travelledFraction;
    final phiDeltaDegrees = phiVelocityDegreesPerSecond * travelledFraction;
    thetaVelocityDegreesPerSecond *= velocityDecayFactor;
    phiVelocityDegreesPerSecond *= velocityDecayFactor;
    return (
      thetaDeltaDegrees: thetaDeltaDegrees,
      phiDeltaDegrees: phiDeltaDegrees,
    );
  }
}
