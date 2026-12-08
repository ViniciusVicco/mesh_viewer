import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:mesh_viewer/src/camera/orbit_camera_limits.dart';
import 'package:mesh_viewer/src/camera/orbit_camera_orbit.dart';
import 'package:mesh_viewer/src/camera/orbit_camera_step_sizes.dart';
import 'package:mesh_viewer/src/commands/mesh_viewer_command.dart';
import 'package:mesh_viewer/src/commands/mesh_viewer_standard_camera_view.dart';
import 'package:mesh_viewer/src/controller/mesh_viewer_load_state.dart';
import 'package:mesh_viewer/src/delegate/mesh_viewer_delegate.dart';
import 'package:mesh_viewer/src/scene/mesh_up_axis.dart';

/// Controls camera state and commands for a [MeshViewer].
class MeshViewerController extends ChangeNotifier {
  /// Creates a mesh viewer controller.
  MeshViewerController({
    this.initialCameraOrbit = OrbitCameraOrbit.modelViewerDefaultOrbit,
    this.cameraLimits = const OrbitCameraLimits(),
    this.cameraStepSizes = const OrbitCameraStepSizes(),
    this.cameraTransitionDecayDuration = const Duration(milliseconds: 50),
  }) : _cameraOrbit = initialCameraOrbit.clampedToLimits(cameraLimits),
       _goalCameraOrbit = initialCameraOrbit.clampedToLimits(cameraLimits);

  /// Initial camera orbit used by reset commands.
  final OrbitCameraOrbit initialCameraOrbit;

  /// Limits applied to camera commands and setters.
  final OrbitCameraLimits cameraLimits;

  /// Relative rotation and zoom steps used by commands.
  final OrbitCameraStepSizes cameraStepSizes;

  /// Transition decay duration for command-driven camera movement.
  final Duration cameraTransitionDecayDuration;

  OrbitCameraOrbit _cameraOrbit;
  late OrbitCameraOrbit _goalCameraOrbit;
  ({double x, double y, double z})? _cameraTargetInFileCoordinates;
  ({double x, double y, double z})? _goalCameraTargetInFileCoordinates;
  MeshViewerLoadState _loadState = const MeshViewerIdleState();
  Future<Uint8List?> Function()? _meshViewerFrameCapturer;
  MeshViewerDelegate? _meshViewerDelegate;
  VoidCallback? _requestTransition;
  VoidCallback? _cancelTransition;
  VoidCallback? _stopInertia;
  Object? _cameraDriverOwner;
  double? _sceneMaximumPhiDegrees;
  MeshUpAxis? _upAxisOverride;
  MeshUpAxis? _lastDrawnEffectiveUpAxis;
  bool _isDisposed = false;

  /// Camera limits after applying any maximum vertical angle imposed by the
  /// scene, such as while the ground is visible.
  OrbitCameraLimits get effectiveCameraLimits {
    final sceneMaximumPhiDegrees = _sceneMaximumPhiDegrees;
    if (sceneMaximumPhiDegrees == null) return cameraLimits;
    return OrbitCameraLimits(
      minimumPhiDegrees: cameraLimits.minimumPhiDegrees,
      maximumPhiDegrees: math.max(
        cameraLimits.minimumPhiDegrees,
        math.min(cameraLimits.maximumPhiDegrees, sceneMaximumPhiDegrees),
      ),
      minimumRadiusPercent: cameraLimits.minimumRadiusPercent,
      maximumRadiusPercent: cameraLimits.maximumRadiusPercent,
    );
  }

  /// Current orbit rendered by the viewer.
  OrbitCameraOrbit get cameraOrbit => _cameraOrbit;

  /// Target orbit used while commands transition.
  OrbitCameraOrbit get goalCameraOrbit => _goalCameraOrbit;

  /// Current camera target in original file coordinates.
  ({double x, double y, double z})? get cameraTargetInFileCoordinates =>
      _cameraTargetInFileCoordinates;

  /// Target camera point used by transition commands.
  ({double x, double y, double z})? get goalCameraTargetInFileCoordinates =>
      _goalCameraTargetInFileCoordinates;

  /// Current loading state.
  MeshViewerLoadState get loadState => _loadState;

  /// Up axis chosen with [ToggleUpAxisCommand], or null when none is active.
  ///
  /// Always [MeshUpAxis.y] or [MeshUpAxis.z] when set. It wins over the style
  /// and over the detection. A new source and a change of the style's up axis
  /// clear it.
  MeshUpAxis? get upAxisOverride => _upAxisOverride;

  /// Executes a typed camera command.
  bool execute(MeshViewerCommand command) {
    final requestTransition = _requestTransition;
    final hasMountedCameraDriver = requestTransition != null;
    if (!hasMountedCameraDriver) {
      _resolveCommand(command);
      _applyGoalImmediately();
      return true;
    }

    _stopInertia?.call();
    final delegate = _meshViewerDelegate;
    if (delegate != null && !delegate.shouldExecuteMeshViewerCommand(command)) {
      return false;
    }

    _resolveCommand(command);
    delegate?.onMeshViewerCommandExecuted(command);
    if (command is ToggleUpAxisCommand) return true;
    if (_loadState is MeshViewerLoadedState) {
      requestTransition();
    } else {
      _applyGoalImmediately();
    }
    return true;
  }

  /// Creates a callback suitable for an app-owned button.
  VoidCallback callbackForCommand(MeshViewerCommand command) {
    return () => execute(command);
  }

  void attachMeshViewerCameraDriver({
    required Object owner,
    required VoidCallback requestTransition,
    required VoidCallback cancelTransition,
    required VoidCallback stopInertia,
  }) {
    _cameraDriverOwner = owner;
    _requestTransition = requestTransition;
    _cancelTransition = cancelTransition;
    _stopInertia = stopInertia;
  }

  bool isMeshViewerCameraDriverOwner(Object owner) =>
      identical(_cameraDriverOwner, owner);

  void detachMeshViewerCameraDriver(Object owner) {
    if (!identical(_cameraDriverOwner, owner)) return;
    _cameraDriverOwner = null;
    _requestTransition = null;
    _cancelTransition = null;
    _stopInertia = null;
  }

  /// Applies or clears the maximum vertical orbit angle imposed by the scene.
  ///
  /// Called by [MeshViewer]; apps should not call this. The widget overwrites
  /// the value on every attach and every ground toggle.
  ///
  /// The current and goal orbits are clamped at once. Listeners are notified
  /// only when the current orbit changes, after the frame when called while
  /// the framework is building, laying out or painting.
  void applyMeshViewerSceneMaximumPhiDegrees(double? maximumPhiDegrees) {
    _sceneMaximumPhiDegrees = maximumPhiDegrees;
    final limits = effectiveCameraLimits;
    final clampedCameraOrbit = _cameraOrbit.clampedToLimits(limits);
    final hasOrbitChanged = _cameraOrbit != clampedCameraOrbit;
    _cameraOrbit = clampedCameraOrbit;
    _goalCameraOrbit = _goalCameraOrbit.clampedToLimits(limits);
    if (hasOrbitChanged) _notifyListenersNowOrAfterFrame();
  }

  void attachMeshViewerDelegate(MeshViewerDelegate delegate) {
    _meshViewerDelegate = delegate;
  }

  void detachMeshViewerDelegate(MeshViewerDelegate delegate) {
    if (identical(_meshViewerDelegate, delegate)) _meshViewerDelegate = null;
  }

  void applyCameraTransitionFrame(
    OrbitCameraOrbit cameraOrbit,
    ({double x, double y, double z})? cameraTarget,
  ) {
    final clampedCameraOrbit = cameraOrbit.clampedToLimits(
      effectiveCameraLimits,
    );
    final hasOrbitChanged = _cameraOrbit != clampedCameraOrbit;
    final hasTargetChanged = _cameraTargetInFileCoordinates != cameraTarget;
    if (!hasOrbitChanged && !hasTargetChanged) return;
    _cameraOrbit = clampedCameraOrbit;
    _cameraTargetInFileCoordinates = cameraTarget;
    notifyListeners();
  }

  /// Clears the up axis override and resets the camera for a new source.
  ///
  /// Called by [MeshViewer]; apps should not call this.
  void resetCameraForNewSource() {
    _lastDrawnEffectiveUpAxis = null;
    clearUpAxisOverrideFromMeshViewer();
    _resetCameraOrbitAndTarget();
  }

  /// Resets the camera after the scene frame changed, keeping the up axis
  /// override.
  ///
  /// Called by [MeshViewer]; apps should not call this.
  void resetCameraForUpAxisChange() => _resetCameraOrbitAndTarget();

  /// Records the up axis the viewer draws, so [ToggleUpAxisCommand] can pick
  /// the opposite one.
  ///
  /// Called by [MeshViewer]; apps should not call this.
  void updateEffectiveUpAxisFromMeshViewer(MeshUpAxis effectiveUpAxis) {
    _lastDrawnEffectiveUpAxis = effectiveUpAxis;
  }

  /// Clears [upAxisOverride].
  ///
  /// Called by [MeshViewer]; apps should not call this. Listeners are
  /// notified only when an override was active, after the frame when called
  /// while the framework is building, laying out or painting.
  void clearUpAxisOverrideFromMeshViewer() {
    if (_upAxisOverride == null) return;
    _upAxisOverride = null;
    _notifyListenersNowOrAfterFrame();
  }

  void _resetCameraOrbitAndTarget() {
    _cancelTransition?.call();
    final resetOrbit = initialCameraOrbit.clampedToLimits(
      effectiveCameraLimits,
    );
    final hasOrbitChanged = _cameraOrbit != resetOrbit;
    final hasTargetChanged = _cameraTargetInFileCoordinates != null;
    _cameraOrbit = resetOrbit;
    _goalCameraOrbit = resetOrbit;
    _cameraTargetInFileCoordinates = null;
    _goalCameraTargetInFileCoordinates = null;
    if (hasOrbitChanged || hasTargetChanged) _notifyListenersNowOrAfterFrame();
  }

  /// Sets an orbit immediately, cancelling transitions.
  void setCameraOrbit(
    double thetaDegrees,
    double phiDegrees,
    double radiusPercent,
  ) {
    _cancelTransition?.call();
    final requestedCameraOrbit = OrbitCameraOrbit(
      thetaDegrees: thetaDegrees,
      phiDegrees: phiDegrees,
      radiusPercent: radiusPercent,
    ).clampedToLimits(effectiveCameraLimits);
    final hasChanged = _cameraOrbit != requestedCameraOrbit;
    _cameraOrbit = requestedCameraOrbit;
    _goalCameraOrbit = requestedCameraOrbit;
    if (hasChanged) notifyListeners();
  }

  /// Restores [initialCameraOrbit] immediately.
  void resetCameraOrbit() {
    setCameraOrbit(
      initialCameraOrbit.thetaDegrees,
      initialCameraOrbit.phiDegrees,
      initialCameraOrbit.radiusPercent,
    );
  }

  void preserveCurrentCameraStateAsGoal() {
    _goalCameraOrbit = _cameraOrbit;
    _goalCameraTargetInFileCoordinates = _cameraTargetInFileCoordinates;
  }

  /// Sets the camera target in original file coordinates.
  void setCameraTarget(double x, double y, double z) {
    _cancelTransition?.call();
    final target = (x: x, y: y, z: z);
    final hasChanged = _cameraTargetInFileCoordinates != target;

    _cameraTargetInFileCoordinates = target;
    _goalCameraTargetInFileCoordinates = target;
    if (hasChanged) notifyListeners();
  }

  /// Restores the default mesh-center camera target.
  void resetCameraTarget() {
    _cancelTransition?.call();
    final hasChanged = _cameraTargetInFileCoordinates != null;
    _cameraTargetInFileCoordinates = null;
    _goalCameraTargetInFileCoordinates = null;
    if (hasChanged) notifyListeners();
  }

  /// Captures the current frame as PNG bytes.
  Future<Uint8List?> captureCurrentFrameAsPngBytes() async {
    final meshViewerFrameCapturer = _meshViewerFrameCapturer;
    if (meshViewerFrameCapturer == null) return null;
    return meshViewerFrameCapturer();
  }

  void attachMeshViewerFrameCapturer(
    Future<Uint8List?> Function() meshViewerFrameCapturer,
  ) {
    _meshViewerFrameCapturer = meshViewerFrameCapturer;
  }

  void detachMeshViewerFrameCapturer(
    Future<Uint8List?> Function() meshViewerFrameCapturer,
  ) {
    if (identical(_meshViewerFrameCapturer, meshViewerFrameCapturer) ||
        _meshViewerFrameCapturer == meshViewerFrameCapturer) {
      _meshViewerFrameCapturer = null;
    }
  }

  void updateLoadStateFromMeshViewer(MeshViewerLoadState loadState) {
    _loadState = loadState;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  void _notifyListenersNowOrAfterFrame() {
    if (SchedulerBinding.instance.schedulerPhase !=
        SchedulerPhase.persistentCallbacks) {
      notifyListeners();
      return;
    }
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_isDisposed) notifyListeners();
    });
  }

  void _resolveCommand(MeshViewerCommand command) {
    switch (command) {
      case RotateCameraByStepCommand():
        _resolveRotationCommand(command);
      case ZoomCameraByStepCommand():
        _resolveZoomCommand(command);
      case SetCameraOrbitCommand(:final cameraOrbit):
        _goalCameraOrbit = _withNearestEquivalentTheta(cameraOrbit);
      case ResetCameraCommand():
        _goalCameraOrbit = _withNearestEquivalentTheta(initialCameraOrbit);
        _goalCameraTargetInFileCoordinates = null;
      case ShowStandardCameraViewCommand(:final standardCameraView):
        _goalCameraOrbit = _resolveStandardCameraView(standardCameraView);
      case ToggleUpAxisCommand():
        _upAxisOverride =
            (_lastDrawnEffectiveUpAxis ?? MeshUpAxis.y) == MeshUpAxis.y
            ? MeshUpAxis.z
            : MeshUpAxis.y;
        _notifyListenersNowOrAfterFrame();
    }
    _goalCameraOrbit = _goalCameraOrbit.clampedToLimits(effectiveCameraLimits);
  }

  void _resolveRotationCommand(RotateCameraByStepCommand command) {
    final thetaDelta = command.isLeft
        ? cameraStepSizes.thetaStepDegrees
        : command.isRight
        ? -cameraStepSizes.thetaStepDegrees
        : 0;
    final phiDelta = command.isUp
        ? cameraStepSizes.phiStepDegrees
        : command.isDown
        ? -cameraStepSizes.phiStepDegrees
        : 0;
    _goalCameraOrbit = _goalCameraOrbit.copyWith(
      thetaDegrees: _goalCameraOrbit.thetaDegrees + thetaDelta,
      phiDegrees: _goalCameraOrbit.phiDegrees + phiDelta,
    );
  }

  void _resolveZoomCommand(ZoomCameraByStepCommand command) {
    final radiusDelta = command.isZoomIn
        ? -cameraStepSizes.radiusStepPercent
        : cameraStepSizes.radiusStepPercent;
    _goalCameraOrbit = _goalCameraOrbit.copyWith(
      radiusPercent: _goalCameraOrbit.radiusPercent + radiusDelta,
    );
  }

  OrbitCameraOrbit _resolveStandardCameraView(
    MeshViewerStandardCameraView standardCameraView,
  ) {
    final thetaDegrees = switch (standardCameraView) {
      MeshViewerStandardCameraView.front => 0,
      MeshViewerStandardCameraView.back => 180,
      MeshViewerStandardCameraView.right => 90,
      MeshViewerStandardCameraView.left => -90,
      MeshViewerStandardCameraView.top ||
      MeshViewerStandardCameraView.bottom => _goalCameraOrbit.thetaDegrees,
    };
    final phiDegrees = switch (standardCameraView) {
      MeshViewerStandardCameraView.top =>
        effectiveCameraLimits.minimumPhiDegrees,
      MeshViewerStandardCameraView.bottom =>
        effectiveCameraLimits.maximumPhiDegrees,
      _ => 90.0,
    };
    return _withNearestEquivalentTheta(
      _goalCameraOrbit.copyWith(
        thetaDegrees: thetaDegrees.toDouble(),
        phiDegrees: phiDegrees,
      ),
    );
  }

  OrbitCameraOrbit _withNearestEquivalentTheta(OrbitCameraOrbit orbit) {
    final currentTheta = _goalCameraOrbit.thetaDegrees;
    final thetaOffset = orbit.thetaDegrees - currentTheta;
    final nearestTheta =
        currentTheta + (thetaOffset - (thetaOffset / 360).round() * 360);
    return orbit.copyWith(thetaDegrees: nearestTheta);
  }

  void _applyGoalImmediately() {
    final hasOrbitChanged = _cameraOrbit != _goalCameraOrbit;
    final hasTargetChanged =
        _cameraTargetInFileCoordinates != _goalCameraTargetInFileCoordinates;
    _cameraOrbit = _goalCameraOrbit;
    _cameraTargetInFileCoordinates = _goalCameraTargetInFileCoordinates;
    if (hasOrbitChanged || hasTargetChanged) notifyListeners();
  }
}
