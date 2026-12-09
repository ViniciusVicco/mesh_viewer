import 'dart:ui';

import 'package:flutter/painting.dart' show Alignment;
import 'package:mesh_viewer/src/scene/mesh_rotation_pivot.dart';
import 'package:mesh_viewer/src/scene/mesh_up_axis.dart';

/// Scene references that anchor the mesh in space: up axis, rotation pivot,
/// ground grid, ground shadow, axis gizmo and pivot marker.
///
/// The defaults draw nothing extra and keep the previous viewer behavior.
final class MeshSceneAnchorStyle {
  /// Creates a scene anchor style.
  const MeshSceneAnchorStyle({
    this.upAxis = MeshUpAxis.y,
    this.rotationPivot = MeshRotationPivot.center,
    this.showGroundGrid = false,
    this.showGroundShadow = false,
    this.showAxisGizmo = false,
    this.showRotationPivotMarker = false,
    this.groundGridColor = const Color(0x33FFFFFF),
    this.groundShadowColor = const Color(0x55000000),
    this.axisGizmoAlignment = Alignment.bottomLeft,
  });

  /// Maximum orbit phi, in degrees, while the ground is visible.
  ///
  /// Keeps the camera above the ground plane.
  static const double maximumPhiDegreesWhileGroundIsVisible = 88;

  /// File axis that points up in the scene.
  ///
  /// [MeshUpAxis.automatic] picks [MeshUpAxis.y] or [MeshUpAxis.z] from the
  /// mesh's flat base after loading.
  final MeshUpAxis upAxis;

  /// Point of the mesh around which the camera orbits.
  final MeshRotationPivot rotationPivot;

  /// Whether the ground grid is drawn under the mesh.
  final bool showGroundGrid;

  /// Whether the mesh shadow is drawn on the ground.
  final bool showGroundShadow;

  /// Whether the axis gizmo is drawn over the viewport.
  final bool showAxisGizmo;

  /// Whether a marker shows the rotation pivot while the camera moves.
  final bool showRotationPivotMarker;

  /// Color of the ground grid lines.
  final Color groundGridColor;

  /// Color of the ground shadow.
  final Color groundShadowColor;

  /// Viewport position where the axis gizmo is drawn.
  final Alignment axisGizmoAlignment;

  /// Whether the ground grid or the ground shadow is visible.
  bool get showsGround => showGroundGrid || showGroundShadow;

  /// Copies this style with selected values replaced.
  MeshSceneAnchorStyle copyWith({
    MeshUpAxis? upAxis,
    MeshRotationPivot? rotationPivot,
    bool? showGroundGrid,
    bool? showGroundShadow,
    bool? showAxisGizmo,
    bool? showRotationPivotMarker,
    Color? groundGridColor,
    Color? groundShadowColor,
    Alignment? axisGizmoAlignment,
  }) {
    return MeshSceneAnchorStyle(
      upAxis: upAxis ?? this.upAxis,
      rotationPivot: rotationPivot ?? this.rotationPivot,
      showGroundGrid: showGroundGrid ?? this.showGroundGrid,
      showGroundShadow: showGroundShadow ?? this.showGroundShadow,
      showAxisGizmo: showAxisGizmo ?? this.showAxisGizmo,
      showRotationPivotMarker:
          showRotationPivotMarker ?? this.showRotationPivotMarker,
      groundGridColor: groundGridColor ?? this.groundGridColor,
      groundShadowColor: groundShadowColor ?? this.groundShadowColor,
      axisGizmoAlignment: axisGizmoAlignment ?? this.axisGizmoAlignment,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is MeshSceneAnchorStyle &&
        other.upAxis == upAxis &&
        other.rotationPivot == rotationPivot &&
        other.showGroundGrid == showGroundGrid &&
        other.showGroundShadow == showGroundShadow &&
        other.showAxisGizmo == showAxisGizmo &&
        other.showRotationPivotMarker == showRotationPivotMarker &&
        other.groundGridColor == groundGridColor &&
        other.groundShadowColor == groundShadowColor &&
        other.axisGizmoAlignment == axisGizmoAlignment;
  }

  @override
  int get hashCode => Object.hash(
    upAxis,
    rotationPivot,
    showGroundGrid,
    showGroundShadow,
    showAxisGizmo,
    showRotationPivotMarker,
    groundGridColor,
    groundShadowColor,
    axisGizmoAlignment,
  );
}
