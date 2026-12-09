import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:mesh_viewer/src/camera/orbit_camera_matrices.dart';
import 'package:mesh_viewer/src/camera/orbit_camera_orbit.dart';
import 'package:mesh_viewer/src/controller/mesh_viewer_controller.dart';
import 'package:mesh_viewer/src/controller/mesh_viewer_load_state.dart';
import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';
import 'package:mesh_viewer/src/formats/mesh_loading_limits.dart';
import 'package:mesh_viewer/src/geometry/indexed_triangle_mesh.dart';
import 'package:mesh_viewer/src/geometry/mesh_file_color_kind.dart';
import 'package:mesh_viewer/src/delegate/mesh_viewer_delegate.dart';
import 'package:mesh_viewer/src/interaction/orbit_camera_gesture_controller.dart';
import 'package:mesh_viewer/src/interaction/orbit_camera_transition.dart';
import 'package:mesh_viewer/src/loading/mesh_file_loader.dart';
import 'package:mesh_viewer/src/loading/mesh_loading_result.dart';
import 'package:mesh_viewer/src/rendering/canvas/canvas_mesh_renderer.dart';
import 'package:mesh_viewer/src/rendering/mesh_frame_parameters.dart';
import 'package:mesh_viewer/src/rendering/mesh_renderer.dart';
import 'package:mesh_viewer/src/rendering/mesh_renderer_kind.dart';
import 'package:mesh_viewer/src/rendering/mesh_renderer_selector.dart';
import 'package:mesh_viewer/src/rendering/mesh_viewer_style.dart';
import 'package:mesh_viewer/src/scene/mesh_axis_gizmo_painter.dart';
import 'package:mesh_viewer/src/scene/mesh_scene_anchor_style.dart';
import 'package:mesh_viewer/src/scene/mesh_scene_frame.dart';
import 'package:mesh_viewer/src/scene/mesh_scene_layer_painter.dart';
import 'package:mesh_viewer/src/scene/mesh_up_axis.dart';
import 'package:mesh_viewer/src/scene/mesh_up_axis_detection.dart';
import 'package:mesh_viewer/src/widget/mesh_viewer_painter.dart';
import 'package:mesh_viewer/src/widget/mesh_viewer_source.dart';
import 'package:vector_math/vector_math_64.dart' show Vector3;

/// Widget that loads and renders a mesh with touch camera controls.
class MeshViewer extends StatefulWidget {
  /// Creates a mesh viewer widget.
  const MeshViewer({
    super.key,
    required this.source,
    this.controller,
    this.style = const MeshViewerStyle(),
    this.rendererPreference = MeshRendererPreference.automatic,
    this.enableTouch = true,
    this.loadingLimits = const MeshLoadingLimits(),
    this.onMeshLoaded,
    this.onMeshViewerFailed,
    this.delegate,
    this.loadingBuilder,
    this.failureBuilder,
  });

  /// Mesh source supplied by the app.
  final MeshViewerSource source;

  /// Optional controller shared with app-owned controls.
  final MeshViewerController? controller;

  /// Visual style shared by the renderers.
  final MeshViewerStyle style;

  /// Renderer selection requested by the app.
  final MeshRendererPreference rendererPreference;

  /// Enables one-finger orbit, pinch zoom and two-finger pan.
  final bool enableTouch;

  /// Safety limits applied while loading the source.
  final MeshLoadingLimits loadingLimits;

  /// Called after the first frame is ready.
  final void Function(MeshViewerLoadedInformation information)? onMeshLoaded;

  /// Called when loading or rendering fails.
  final void Function(MeshViewerFailure failure)? onMeshViewerFailed;

  /// Optional delegate for app-specific callbacks and command vetoes.
  final MeshViewerDelegate? delegate;

  /// Replaces the default loading widget.
  final WidgetBuilder? loadingBuilder;

  /// Replaces the default failure widget.
  final Widget Function(BuildContext context, MeshViewerFailure failure)?
  failureBuilder;

  /// Time the rotation pivot marker stays visible after the camera settles.
  static const Duration rotationPivotMarkerHideDelay = Duration(
    milliseconds: 400,
  );

  @override
  State<MeshViewer> createState() => _MeshViewerState();
}

class _MeshViewerState extends State<MeshViewer> with TickerProviderStateMixin {
  MeshViewerController? ownedMeshViewerController;
  late OrbitCameraGestureController orbitCameraGestureController;
  late OrbitCameraTransition orbitCameraTransition;
  MeshViewerController? cameraDriverController;
  MeshViewerDelegate? delegateAttachedToController;
  final ValueNotifier<bool> rotationPivotMarkerVisibility = ValueNotifier(
    false,
  );
  Timer? rotationPivotMarkerHideTimer;
  int meshLoadGeneration = 0;
  MeshViewerLoadState currentLoadState = const MeshViewerIdleState();
  IndexedTriangleMesh? loadedMesh;
  MeshSceneFrame? loadedMeshSceneFrame;
  MeshRenderer? activeMeshRenderer;
  int loadedSourceTriangleCount = 0;
  MeshFileColorKind loadedFileColorKind = MeshFileColorKind.none;
  MeshUpAxisDetection loadedUpAxisDetection = MeshUpAxisDetection.notDetected;
  MeshUpAxis? lastReportedEffectiveUpAxis;
  Stopwatch meshLoadStopwatch = Stopwatch();
  bool hasReportedMeshLoaded = false;
  bool flutterGpuRenderingFailedInCurrentLoad = false;
  Size lastPaintedLogicalViewportSize = Size.zero;
  OrbitCameraMatrices? lastPaintedCameraMatrices;
  late final Future<Uint8List?> Function() frameCapturerRegisteredOnController =
      captureCurrentFrameAsPngBytes;

  MeshViewerController get effectiveMeshViewerController =>
      widget.controller ??
      (ownedMeshViewerController ??= MeshViewerController());

  @override
  void initState() {
    super.initState();
    orbitCameraGestureController = createOrbitCameraGestureController();
    attachCameraController(effectiveMeshViewerController);
    effectiveMeshViewerController.attachMeshViewerFrameCapturer(
      frameCapturerRegisteredOnController,
    );
    scheduleMicrotask(startLoadingMeshFromCurrentSource);
  }

  @override
  void didUpdateWidget(covariant MeshViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      final oldController = oldWidget.controller ?? ownedMeshViewerController;
      if (oldController != null) detachCameraController(oldController);
      (oldWidget.controller ?? ownedMeshViewerController)
          ?.detachMeshViewerFrameCapturer(frameCapturerRegisteredOnController);
      orbitCameraGestureController.dispose();
      orbitCameraGestureController = createOrbitCameraGestureController();
      attachCameraController(effectiveMeshViewerController);
      effectiveMeshViewerController.attachMeshViewerFrameCapturer(
        frameCapturerRegisteredOnController,
      );
      final loadStateForNewController = currentLoadState;
      scheduleMicrotask(
        () => effectiveMeshViewerController.updateLoadStateFromMeshViewer(
          loadStateForNewController,
        ),
      );
    } else if (oldWidget.delegate != widget.delegate) {
      final oldDelegate = delegateAttachedToController;
      if (oldDelegate != null) {
        effectiveMeshViewerController.detachMeshViewerDelegate(oldDelegate);
      }
      delegateAttachedToController = widget.delegate;
      if (widget.delegate != null) {
        effectiveMeshViewerController.attachMeshViewerDelegate(
          widget.delegate!,
        );
      }
    }
    final loadingLimitsChanged =
        oldWidget.loadingLimits.maximumFileSizeInBytes !=
            widget.loadingLimits.maximumFileSizeInBytes ||
        oldWidget.loadingLimits.maximumTriangleCount !=
            widget.loadingLimits.maximumTriangleCount;
    final sourceChanged = oldWidget.source != widget.source;
    final needsNewMesh =
        sourceChanged ||
        oldWidget.rendererPreference != widget.rendererPreference ||
        loadingLimitsChanged;
    if (oldWidget.style.sceneAnchor.upAxis != widget.style.sceneAnchor.upAxis) {
      effectiveMeshViewerController.clearUpAxisOverrideFromMeshViewer();
    }
    final loadedMeshForSceneFrame = sourceChanged ? null : loadedMesh;
    final previousEffectiveUpAxis = loadedMeshSceneFrame?.upAxis;
    final effectiveUpAxisChanged =
        loadedMeshForSceneFrame != null &&
        previousEffectiveUpAxis != null &&
        previousEffectiveUpAxis != resolveEffectiveUpAxis();
    final sceneFrameInputsChanged =
        loadedMeshForSceneFrame != null &&
        (effectiveUpAxisChanged ||
            oldWidget.style.sceneAnchor.rotationPivot !=
                widget.style.sceneAnchor.rotationPivot);
    if (sceneFrameInputsChanged) {
      loadedMeshSceneFrame = buildSceneFrameForMesh(loadedMeshForSceneFrame);
    }
    if (effectiveUpAxisChanged) reportEffectiveUpAxisChangeAfterFrame();
    if (sourceChanged) {
      effectiveMeshViewerController.resetCameraForNewSource();
    } else if (sceneFrameInputsChanged) {
      effectiveMeshViewerController.resetCameraForUpAxisChange();
    }
    if (oldWidget.style.sceneAnchor.showRotationPivotMarker &&
        !widget.style.sceneAnchor.showRotationPivotMarker) {
      rotationPivotMarkerHideTimer?.cancel();
      rotationPivotMarkerVisibility.value = false;
    }
    if (oldWidget.style.sceneAnchor.showsGround !=
        widget.style.sceneAnchor.showsGround) {
      applySceneMaximumPhiDegreesToController(effectiveMeshViewerController);
    }
    if (needsNewMesh) scheduleMicrotask(startLoadingMeshFromCurrentSource);
  }

  @override
  void dispose() {
    meshLoadGeneration++;
    final mountedController = cameraDriverController;
    if (mountedController != null) detachCameraController(mountedController);
    effectiveMeshViewerController.detachMeshViewerFrameCapturer(
      frameCapturerRegisteredOnController,
    );
    orbitCameraGestureController.dispose();
    rotationPivotMarkerHideTimer?.cancel();
    rotationPivotMarkerVisibility.dispose();
    activeMeshRenderer?.dispose();
    activeMeshRenderer = null;
    loadedMesh = null;
    loadedMeshSceneFrame = null;
    lastPaintedCameraMatrices = null;
    ownedMeshViewerController?.dispose();
    super.dispose();
  }

  Future<Uint8List?> captureCurrentFrameAsPngBytes() async {
    final mesh = loadedMesh;
    final sceneFrame = loadedMeshSceneFrame;
    final meshRenderer = activeMeshRenderer;
    final logicalViewportSize = lastPaintedLogicalViewportSize;
    final hasPaintedFrame =
        mounted &&
        mesh != null &&
        sceneFrame != null &&
        meshRenderer != null &&
        !logicalViewportSize.isEmpty;
    if (!hasPaintedFrame) return null;
    final frameParameters = buildFrameParametersForLogicalSize(
      mesh,
      sceneFrame,
      logicalViewportSize,
      MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0,
    );
    final capturedMeshImage = await meshRenderer.renderMeshFrameToImage(
      frameParameters.withTransparentMeshBackground(),
    );
    if (capturedMeshImage == null) return null;
    ui.Picture? composedPicture;
    ui.Image? composedImage;
    try {
      composedPicture = composeCapturedSceneLayers(
        frameParameters,
        capturedMeshImage,
      );
      composedImage = await composedPicture.toImage(
        frameParameters.physicalRenderWidth,
        frameParameters.physicalRenderHeight,
      );
      final pngByteData = await composedImage.toByteData(
        format: ui.ImageByteFormat.png,
      );
      return pngByteData?.buffer.asUint8List(
        pngByteData.offsetInBytes,
        pngByteData.lengthInBytes,
      );
    } finally {
      composedImage?.dispose();
      composedPicture?.dispose();
      capturedMeshImage.dispose();
    }
  }

  ui.Picture composeCapturedSceneLayers(
    MeshFrameParameters frameParameters,
    ui.Image capturedMeshImage,
  ) {
    final logicalViewportSize = frameParameters.logicalViewportSize;
    final pictureRecorder = ui.PictureRecorder();
    final pictureCanvas = Canvas(pictureRecorder);
    pictureCanvas.scale(
      frameParameters.physicalRenderWidth / logicalViewportSize.width,
      frameParameters.physicalRenderHeight / logicalViewportSize.height,
    );
    MeshSceneLayerPainter.paintBackgroundAndGround(
      pictureCanvas,
      frameParameters,
    );
    pictureCanvas.drawImageRect(
      capturedMeshImage,
      Rect.fromLTWH(
        0,
        0,
        capturedMeshImage.width.toDouble(),
        capturedMeshImage.height.toDouble(),
      ),
      Offset.zero & logicalViewportSize,
      Paint(),
    );
    final sceneAnchor = frameParameters.style.sceneAnchor;
    if (sceneAnchor.showAxisGizmo) {
      MeshAxisGizmoPainter.paintAxisGizmo(
        pictureCanvas,
        logicalViewportSize,
        frameParameters.cameraMatrices.viewMatrix,
        sceneAnchor.axisGizmoAlignment,
      );
    }
    return pictureRecorder.endRecording();
  }

  void attachCameraController(MeshViewerController controller) {
    cameraDriverController = controller;
    orbitCameraTransition = OrbitCameraTransition(
      tickerProvider: this,
      controller: controller,
      readCameraTargetCenter: readDefaultCameraTargetInFileCoordinates,
    );
    controller.addListener(handleCameraControllerChanged);
    final drawnSceneFrame = loadedMeshSceneFrame;
    if (drawnSceneFrame != null) {
      controller.updateEffectiveUpAxisFromMeshViewer(drawnSceneFrame.upAxis);
    }
    lastReportedCameraOrbit = controller.cameraOrbit;
    controller.attachMeshViewerCameraDriver(
      owner: this,
      requestTransition: orbitCameraTransition.start,
      cancelTransition: () =>
          orbitCameraTransition.stop(preserveCurrentState: true),
      stopInertia: orbitCameraGestureController.stopInertia,
    );
    final delegate = widget.delegate;
    if (delegate != null) {
      delegateAttachedToController = delegate;
      controller.attachMeshViewerDelegate(delegate);
    }
    applySceneMaximumPhiDegreesToController(controller);
  }

  void applySceneMaximumPhiDegreesToController(
    MeshViewerController controller,
  ) {
    controller.applyMeshViewerSceneMaximumPhiDegrees(
      widget.style.sceneAnchor.showsGround
          ? MeshSceneAnchorStyle.maximumPhiDegreesWhileGroundIsVisible
          : null,
    );
  }

  void detachCameraController(MeshViewerController controller) {
    final isOwner = controller.isMeshViewerCameraDriverOwner(this);
    controller.removeListener(handleCameraControllerChanged);
    if (isOwner) {
      controller.applyMeshViewerSceneMaximumPhiDegrees(null);
      controller.detachMeshViewerCameraDriver(this);
    }
    final delegate = delegateAttachedToController;
    if (delegate != null) controller.detachMeshViewerDelegate(delegate);
    delegateAttachedToController = null;
    orbitCameraTransition.dispose();
    cameraDriverController = null;
  }

  void handleCameraControllerChanged() {
    final controller = cameraDriverController;
    if (controller == null) return;
    if (!controller.isMeshViewerCameraDriverOwner(this)) return;
    rebuildSceneFrameWhenEffectiveUpAxisChanged(controller);
    final cameraOrbit = controller.cameraOrbit;
    if (cameraOrbit == lastReportedCameraOrbit) return;
    lastReportedCameraOrbit = cameraOrbit;
    widget.delegate?.onCameraOrbitChanged(cameraOrbit);
  }

  OrbitCameraOrbit? lastReportedCameraOrbit;

  void rebuildSceneFrameWhenEffectiveUpAxisChanged(
    MeshViewerController controller,
  ) {
    final mesh = loadedMesh;
    final drawnSceneFrame = loadedMeshSceneFrame;
    if (!mounted ||
        mesh == null ||
        drawnSceneFrame == null ||
        drawnSceneFrame.upAxis == resolveEffectiveUpAxis()) {
      return;
    }
    setState(() => loadedMeshSceneFrame = buildSceneFrameForMesh(mesh));
    controller.resetCameraForUpAxisChange();
    reportEffectiveUpAxisChangeAfterFrame();
  }

  OrbitCameraGestureController createOrbitCameraGestureController() {
    return OrbitCameraGestureController(
      meshViewerController: effectiveMeshViewerController,
      tickerProvider: this,
      readViewportLogicalSize: () => lastPaintedLogicalViewportSize,
      readCurrentCameraMatrices: () => lastPaintedCameraMatrices,
      readDefaultCameraTargetInFileCoordinates:
          readDefaultCameraTargetInFileCoordinates,
      constrainPannedCameraTargetInFileCoordinates:
          keepPannedCameraTargetAboveGround,
      onGestureStart: () =>
          orbitCameraTransition.stop(preserveCurrentState: true),
      onGestureFirstUpdate: showRotationPivotMarker,
      onCameraInteractionSettled: hideRotationPivotMarkerAfterDelay,
    );
  }

  void showRotationPivotMarker() {
    if (!widget.style.sceneAnchor.showRotationPivotMarker) return;
    rotationPivotMarkerHideTimer?.cancel();
    rotationPivotMarkerVisibility.value = true;
  }

  void hideRotationPivotMarkerAfterDelay() {
    if (!widget.style.sceneAnchor.showRotationPivotMarker) return;
    rotationPivotMarkerHideTimer?.cancel();
    rotationPivotMarkerHideTimer = Timer(
      MeshViewer.rotationPivotMarkerHideDelay,
      () {
        rotationPivotMarkerVisibility.value = false;
      },
    );
  }

  ({double x, double y, double z}) keepPannedCameraTargetAboveGround(
    ({double x, double y, double z}) pannedCameraTarget,
  ) {
    final mesh = loadedMesh;
    final sceneFrame = loadedMeshSceneFrame;
    if (mesh == null ||
        sceneFrame == null ||
        !widget.style.sceneAnchor.showsGround) {
      return pannedCameraTarget;
    }
    final targetInScene = sceneFrame.modelPointToScene(
      Vector3(
        pannedCameraTarget.x - mesh.originalCenterX,
        pannedCameraTarget.y - mesh.originalCenterY,
        pannedCameraTarget.z - mesh.originalCenterZ,
      ),
    );
    if (targetInScene.y >= sceneFrame.groundHeightInScene) {
      return pannedCameraTarget;
    }
    targetInScene.y = sceneFrame.groundHeightInScene;
    final targetInModel = sceneFrame.scenePointToModel(targetInScene);
    return (
      x: mesh.originalCenterX + targetInModel.x,
      y: mesh.originalCenterY + targetInModel.y,
      z: mesh.originalCenterZ + targetInModel.z,
    );
  }

  MeshUpAxis resolveEffectiveUpAxis() {
    final styleUpAxis = widget.style.sceneAnchor.upAxis;
    return effectiveMeshViewerController.upAxisOverride ??
        (styleUpAxis == MeshUpAxis.automatic
            ? (loadedUpAxisDetection.isConfident
                  ? loadedUpAxisDetection.detectedUpAxis
                  : MeshUpAxis.y)
            : styleUpAxis);
  }

  MeshSceneFrame buildSceneFrameForMesh(IndexedTriangleMesh mesh) {
    final effectiveUpAxis = resolveEffectiveUpAxis();
    effectiveMeshViewerController.updateEffectiveUpAxisFromMeshViewer(
      effectiveUpAxis,
    );
    return MeshSceneFrame.fromCenteredModelBoundingBox(
      centeredModelBoundingBox: mesh.boundingBox,
      upAxis: effectiveUpAxis,
      rotationPivot: widget.style.sceneAnchor.rotationPivot,
    );
  }

  void reportEffectiveUpAxisChangeAfterFrame() {
    final loadGenerationWhenScheduled = meshLoadGeneration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final lastReportedUpAxis = lastReportedEffectiveUpAxis;
      if (!mounted ||
          loadGenerationWhenScheduled != meshLoadGeneration ||
          loadedMesh == null ||
          lastReportedUpAxis == null) {
        return;
      }
      final currentEffectiveUpAxis = resolveEffectiveUpAxis();
      if (currentEffectiveUpAxis == lastReportedUpAxis) return;
      lastReportedEffectiveUpAxis = currentEffectiveUpAxis;
      widget.delegate?.onEffectiveUpAxisChanged(currentEffectiveUpAxis);
    });
  }

  ({double x, double y, double z}) readDefaultCameraTargetInFileCoordinates() {
    final mesh = loadedMesh;
    if (mesh == null) return (x: 0.0, y: 0.0, z: 0.0);
    final sceneFrame = loadedMeshSceneFrame;
    final pivotInModel = sceneFrame?.rotationPivotInModel ?? Vector3.zero();
    return (
      x: mesh.originalCenterX + pivotInModel.x,
      y: mesh.originalCenterY + pivotInModel.y,
      z: mesh.originalCenterZ + pivotInModel.z,
    );
  }

  Future<void> startLoadingMeshFromCurrentSource() async {
    if (!mounted) return;
    final loadGeneration = ++meshLoadGeneration;
    activeMeshRenderer?.dispose();
    activeMeshRenderer = null;
    loadedMesh = null;
    loadedMeshSceneFrame = null;
    loadedUpAxisDetection = MeshUpAxisDetection.notDetected;
    lastReportedEffectiveUpAxis = null;
    hasReportedMeshLoaded = false;
    flutterGpuRenderingFailedInCurrentLoad = false;
    meshLoadStopwatch = Stopwatch()..start();
    applyLoadState(const MeshViewerLoadingState());
    try {
      await selectRendererLoadMeshAndCreateMeshRenderer(loadGeneration);
    } catch (error) {
      reportUnexpectedErrorAsMeshViewerFailure(loadGeneration, error);
    }
  }

  void reportUnexpectedErrorAsMeshViewerFailure(
    int loadGeneration,
    Object error,
  ) {
    if (!mounted || loadGeneration != meshLoadGeneration) return;
    reportMeshViewerFailure(CorruptedMeshFileFailure(reason: error.toString()));
  }

  Future<void> selectRendererLoadMeshAndCreateMeshRenderer(
    int loadGeneration,
  ) async {
    const meshRendererSelector = MeshRendererSelector();
    final meshRendererSelection = await meshRendererSelector.selectMeshRenderer(
      widget.rendererPreference,
    );
    if (!mounted || loadGeneration != meshLoadGeneration) return;
    if (meshRendererSelection is UnavailableMeshRendererSelection) {
      reportMeshViewerFailure(meshRendererSelection.failure);
      return;
    }

    final meshLoadingResult = await loadMeshFromSource(
      widget.source,
      widget.loadingLimits,
      canvasTriangleBudget: meshRendererSelection is CanvasMeshRendererSelection
          ? MeshFileLoader.defaultCanvasTriangleBudget
          : null,
    );
    if (!mounted || loadGeneration != meshLoadGeneration) return;

    switch (meshLoadingResult) {
      case MeshLoadingSuccess(
        :final mesh,
        :final sourceTriangleCount,
        :final fileColorKind,
        :final upAxisDetection,
      ):
        loadedMesh = mesh;
        loadedUpAxisDetection = upAxisDetection;
        loadedMeshSceneFrame = buildSceneFrameForMesh(mesh);
        loadedSourceTriangleCount = sourceTriangleCount;
        loadedFileColorKind = fileColorKind;
        final MeshRenderer createdMeshRenderer;
        try {
          createdMeshRenderer = meshRendererSelector.createMeshRenderer(
            meshRendererSelection,
            mesh,
            onFlutterGpuRenderingFailed: (error) =>
                handleFlutterGpuRenderingFailureDuringPaint(
                  loadGeneration,
                  error,
                ),
          );
        } catch (error) {
          await switchToCanvasAfterFlutterGpuFailure(loadGeneration, error);
          return;
        }
        setState(() => activeMeshRenderer = createdMeshRenderer);
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => reportMeshLoadedAfterFirstPaintedFrame(loadGeneration),
        );
      case MeshLoadingFailed(:final failure):
        reportMeshViewerFailure(failure);
    }
  }

  void handleFlutterGpuRenderingFailureDuringPaint(
    int loadGeneration,
    Object error,
  ) {
    if (loadGeneration != meshLoadGeneration ||
        flutterGpuRenderingFailedInCurrentLoad) {
      return;
    }
    flutterGpuRenderingFailedInCurrentLoad = true;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => switchToCanvasAfterFlutterGpuFailure(loadGeneration, error),
    );
  }

  Future<void> switchToCanvasAfterFlutterGpuFailure(
    int loadGeneration,
    Object error,
  ) async {
    if (!mounted || loadGeneration != meshLoadGeneration) return;
    flutterGpuRenderingFailedInCurrentLoad = true;
    activeMeshRenderer?.dispose();
    activeMeshRenderer = null;
    if (widget.rendererPreference == MeshRendererPreference.flutterGpu) {
      reportMeshViewerFailure(
        FlutterGpuRendererUnavailableFailure(reason: error.toString()),
      );
      return;
    }
    final fullMesh = loadedMesh;
    if (fullMesh == null) return;
    final IndexedTriangleMesh canvasMesh;
    try {
      canvasMesh = await const MeshFileLoader().simplifyMeshForCanvas(
        fullMesh,
        canvasTriangleBudget: MeshFileLoader.defaultCanvasTriangleBudget,
      );
    } catch (simplificationError) {
      reportUnexpectedErrorAsMeshViewerFailure(
        loadGeneration,
        simplificationError,
      );
      return;
    }
    if (!mounted || loadGeneration != meshLoadGeneration) return;
    setState(() {
      loadedMesh = canvasMesh;
      activeMeshRenderer = CanvasMeshRenderer(
        mesh: canvasMesh,
        kind: MeshRendererKind.canvasAfterFlutterGpuFailure,
      );
      flutterGpuRenderingFailedInCurrentLoad = false;
    });
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => reportMeshLoadedAfterFirstPaintedFrame(loadGeneration),
    );
  }

  Future<MeshLoadingResult> loadMeshFromSource(
    MeshViewerSource source,
    MeshLoadingLimits loadingLimits, {
    required int? canvasTriangleBudget,
  }) {
    const meshFileLoader = MeshFileLoader();
    return switch (source) {
      MeshViewerFilePathSource() => meshFileLoader.loadMeshFromFilePath(
        source.filePathWithoutFileScheme,
        loadingLimits: loadingLimits,
        canvasTriangleBudget: canvasTriangleBudget,
      ),
      MeshViewerFileBytesSource(:final fileBytes, :final fileName) =>
        meshFileLoader.loadMeshFromFileBytes(
          fileBytes,
          fileName: fileName,
          loadingLimits: loadingLimits,
          canvasTriangleBudget: canvasTriangleBudget,
        ),
    };
  }

  void applyLoadState(MeshViewerLoadState loadState) {
    setState(() => currentLoadState = loadState);
    effectiveMeshViewerController.updateLoadStateFromMeshViewer(loadState);
  }

  void reportMeshViewerFailure(MeshViewerFailure failure) {
    meshLoadStopwatch.stop();
    applyLoadState(MeshViewerFailedState(failure: failure));
    widget.onMeshViewerFailed?.call(failure);
    widget.delegate?.onMeshViewerFailed(failure);
  }

  void reportMeshLoadedAfterFirstPaintedFrame(int loadGeneration) {
    final mesh = loadedMesh;
    final sceneFrame = loadedMeshSceneFrame;
    final meshRenderer = activeMeshRenderer;
    final isStaleOrAlreadyReported =
        !mounted ||
        loadGeneration != meshLoadGeneration ||
        hasReportedMeshLoaded ||
        flutterGpuRenderingFailedInCurrentLoad ||
        mesh == null ||
        sceneFrame == null ||
        meshRenderer == null;
    if (isStaleOrAlreadyReported) return;
    hasReportedMeshLoaded = true;
    final effectiveUpAxis = sceneFrame.upAxis;
    lastReportedEffectiveUpAxis = effectiveUpAxis;
    meshLoadStopwatch.stop();
    final meshViewerLoadedInformation = MeshViewerLoadedInformation(
      sourceTriangleCount: loadedSourceTriangleCount,
      renderedTriangleCount: meshRenderer.renderedTriangleCount,
      vertexCount: mesh.vertexCount,
      rendererKind: meshRenderer.kind,
      loadDuration: meshLoadStopwatch.elapsed,
      originalBoundingBox: mesh.originalBoundingBox,
      fileColorKind: loadedFileColorKind,
      upAxisDetection: loadedUpAxisDetection,
      effectiveUpAxis: effectiveUpAxis,
    );
    applyLoadState(
      MeshViewerLoadedState(information: meshViewerLoadedInformation),
    );
    widget.delegate?.onUpAxisDetected(loadedUpAxisDetection);
    widget.onMeshLoaded?.call(meshViewerLoadedInformation);
    widget.delegate?.onMeshLoaded(meshViewerLoadedInformation);
  }

  MeshFrameParameters buildFrameParametersForLogicalSize(
    IndexedTriangleMesh mesh,
    MeshSceneFrame sceneFrame,
    Size logicalViewportSize,
    double devicePixelRatio,
  ) {
    final meshViewerController = effectiveMeshViewerController;
    final cameraTargetInFileCoordinates =
        meshViewerController.cameraTargetInFileCoordinates;
    final cameraTargetInScene = cameraTargetInFileCoordinates == null
        ? sceneFrame.rotationPivotInScene
        : sceneFrame.modelPointToScene(
            Vector3(
              cameraTargetInFileCoordinates.x - mesh.originalCenterX,
              cameraTargetInFileCoordinates.y - mesh.originalCenterY,
              cameraTargetInFileCoordinates.z - mesh.originalCenterZ,
            ),
          );
    final cameraMatrices = OrbitCameraMatrices.compute(
      orbit: meshViewerController.cameraOrbit,
      targetPosition: cameraTargetInScene,
      boundingSphereRadius: sceneFrame.framingBoundingSphereRadius,
      viewportAspectRatio:
          logicalViewportSize.width / logicalViewportSize.height,
      modelToSceneMatrix: sceneFrame.modelToSceneMatrix,
    );
    lastPaintedLogicalViewportSize = logicalViewportSize;
    lastPaintedCameraMatrices = cameraMatrices;
    return MeshFrameParameters(
      logicalViewportSize: logicalViewportSize,
      devicePixelRatio: devicePixelRatio,
      cameraMatrices: cameraMatrices,
      style: widget.style,
      sceneFrame: sceneFrame,
      cameraTargetInScene: cameraTargetInScene,
    );
  }

  @override
  Widget build(BuildContext context) {
    final loadState = currentLoadState;
    if (loadState is MeshViewerFailedState) {
      return widget.failureBuilder?.call(context, loadState.failure) ??
          Center(
            child: Text(
              loadState.failure.debugDescription,
              textAlign: TextAlign.center,
            ),
          );
    }
    final mesh = loadedMesh;
    final sceneFrame = loadedMeshSceneFrame;
    final meshRenderer = activeMeshRenderer;
    if (mesh == null || sceneFrame == null || meshRenderer == null) {
      return widget.loadingBuilder?.call(context) ??
          const Center(child: CircularProgressIndicator());
    }
    final devicePixelRatio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    final meshView = SizedBox.expand(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: MeshViewerPainter(
            meshRenderer: meshRenderer,
            buildFrameParameters: (logicalViewportSize) =>
                buildFrameParametersForLogicalSize(
                  mesh,
                  sceneFrame,
                  logicalViewportSize,
                  devicePixelRatio,
                ),
            rotationPivotMarkerVisibility: rotationPivotMarkerVisibility,
            repaint: Listenable.merge([
              effectiveMeshViewerController,
              rotationPivotMarkerVisibility,
            ]),
          ),
        ),
      ),
    );
    if (!widget.enableTouch) return meshView;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onScaleStart: orbitCameraGestureController.handleScaleStart,
      onScaleUpdate: orbitCameraGestureController.handleScaleUpdate,
      onScaleEnd: orbitCameraGestureController.handleScaleEnd,
      child: meshView,
    );
  }
}
