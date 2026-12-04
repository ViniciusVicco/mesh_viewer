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

  @override
  State<MeshViewer> createState() => _MeshViewerState();
}

class _MeshViewerState extends State<MeshViewer> with TickerProviderStateMixin {
  MeshViewerController? ownedMeshViewerController;
  late OrbitCameraGestureController orbitCameraGestureController;
  late OrbitCameraTransition orbitCameraTransition;
  MeshViewerController? cameraDriverController;
  MeshViewerDelegate? delegateAttachedToController;
  int meshLoadGeneration = 0;
  MeshViewerLoadState currentLoadState = const MeshViewerIdleState();
  IndexedTriangleMesh? loadedMesh;
  MeshRenderer? activeMeshRenderer;
  int loadedSourceTriangleCount = 0;
  MeshFileColorKind loadedFileColorKind = MeshFileColorKind.none;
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
    if (sourceChanged) {
      effectiveMeshViewerController.resetCameraForNewSource();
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
    activeMeshRenderer?.dispose();
    activeMeshRenderer = null;
    loadedMesh = null;
    lastPaintedCameraMatrices = null;
    ownedMeshViewerController?.dispose();
    super.dispose();
  }

  Future<Uint8List?> captureCurrentFrameAsPngBytes() async {
    final mesh = loadedMesh;
    final meshRenderer = activeMeshRenderer;
    final logicalViewportSize = lastPaintedLogicalViewportSize;
    final hasPaintedFrame =
        mounted &&
        mesh != null &&
        meshRenderer != null &&
        !logicalViewportSize.isEmpty;
    if (!hasPaintedFrame) return null;
    final frameParameters = buildFrameParametersForLogicalSize(
      mesh,
      logicalViewportSize,
      MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0,
    );
    final capturedImage = await meshRenderer.renderMeshFrameToImage(
      frameParameters,
    );
    if (capturedImage == null) return null;
    final pngByteData = await capturedImage.toByteData(
      format: ui.ImageByteFormat.png,
    );
    capturedImage.dispose();
    return pngByteData?.buffer.asUint8List(
      pngByteData.offsetInBytes,
      pngByteData.lengthInBytes,
    );
  }

  void attachCameraController(MeshViewerController controller) {
    cameraDriverController = controller;
    orbitCameraTransition = OrbitCameraTransition(
      tickerProvider: this,
      controller: controller,
      readCameraTargetCenter: readLoadedMeshCenterInFileCoordinates,
    );
    controller.addListener(handleCameraControllerChanged);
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
  }

  void detachCameraController(MeshViewerController controller) {
    final isOwner = controller.isMeshViewerCameraDriverOwner(this);
    controller.removeListener(handleCameraControllerChanged);
    if (isOwner) controller.detachMeshViewerCameraDriver(this);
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
    final cameraOrbit = controller.cameraOrbit;
    if (cameraOrbit == lastReportedCameraOrbit) return;
    lastReportedCameraOrbit = cameraOrbit;
    widget.delegate?.onCameraOrbitChanged(cameraOrbit);
  }

  OrbitCameraOrbit? lastReportedCameraOrbit;

  OrbitCameraGestureController createOrbitCameraGestureController() {
    return OrbitCameraGestureController(
      meshViewerController: effectiveMeshViewerController,
      tickerProvider: this,
      readViewportLogicalSize: () => lastPaintedLogicalViewportSize,
      readCurrentCameraMatrices: () => lastPaintedCameraMatrices,
      readMeshCenterInFileCoordinates: readLoadedMeshCenterInFileCoordinates,
      onGestureStart: () =>
          orbitCameraTransition.stop(preserveCurrentState: true),
    );
  }

  ({double x, double y, double z}) readLoadedMeshCenterInFileCoordinates() {
    final mesh = loadedMesh;
    if (mesh == null) return (x: 0.0, y: 0.0, z: 0.0);
    return (
      x: mesh.originalCenterX,
      y: mesh.originalCenterY,
      z: mesh.originalCenterZ,
    );
  }

  Future<void> startLoadingMeshFromCurrentSource() async {
    if (!mounted) return;
    final loadGeneration = ++meshLoadGeneration;
    activeMeshRenderer?.dispose();
    activeMeshRenderer = null;
    loadedMesh = null;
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
      ):
        loadedMesh = mesh;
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
    final meshRenderer = activeMeshRenderer;
    final isStaleOrAlreadyReported =
        !mounted ||
        loadGeneration != meshLoadGeneration ||
        hasReportedMeshLoaded ||
        flutterGpuRenderingFailedInCurrentLoad ||
        mesh == null ||
        meshRenderer == null;
    if (isStaleOrAlreadyReported) return;
    hasReportedMeshLoaded = true;
    meshLoadStopwatch.stop();
    final meshViewerLoadedInformation = MeshViewerLoadedInformation(
      sourceTriangleCount: loadedSourceTriangleCount,
      renderedTriangleCount: meshRenderer.renderedTriangleCount,
      vertexCount: mesh.vertexCount,
      rendererKind: meshRenderer.kind,
      loadDuration: meshLoadStopwatch.elapsed,
      originalBoundingBox: mesh.originalBoundingBox,
      fileColorKind: loadedFileColorKind,
    );
    applyLoadState(
      MeshViewerLoadedState(information: meshViewerLoadedInformation),
    );
    widget.onMeshLoaded?.call(meshViewerLoadedInformation);
    widget.delegate?.onMeshLoaded(meshViewerLoadedInformation);
  }

  MeshFrameParameters buildFrameParametersForLogicalSize(
    IndexedTriangleMesh mesh,
    Size logicalViewportSize,
    double devicePixelRatio,
  ) {
    final meshViewerController = effectiveMeshViewerController;
    final cameraTargetInFileCoordinates =
        meshViewerController.cameraTargetInFileCoordinates;
    final cameraTargetInModelCoordinates = cameraTargetInFileCoordinates == null
        ? Vector3.zero()
        : Vector3(
            cameraTargetInFileCoordinates.x - mesh.originalCenterX,
            cameraTargetInFileCoordinates.y - mesh.originalCenterY,
            cameraTargetInFileCoordinates.z - mesh.originalCenterZ,
          );
    final cameraMatrices = OrbitCameraMatrices.compute(
      orbit: meshViewerController.cameraOrbit,
      targetPosition: cameraTargetInModelCoordinates,
      boundingSphereRadius: mesh.boundingBox.boundingSphereRadius,
      viewportAspectRatio:
          logicalViewportSize.width / logicalViewportSize.height,
    );
    lastPaintedLogicalViewportSize = logicalViewportSize;
    lastPaintedCameraMatrices = cameraMatrices;
    return MeshFrameParameters(
      logicalViewportSize: logicalViewportSize,
      devicePixelRatio: devicePixelRatio,
      cameraMatrices: cameraMatrices,
      style: widget.style,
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
    final meshRenderer = activeMeshRenderer;
    if (mesh == null || meshRenderer == null) {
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
                  logicalViewportSize,
                  devicePixelRatio,
                ),
            repaint: effectiveMeshViewerController,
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
