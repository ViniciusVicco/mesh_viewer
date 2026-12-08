# Changelog

## 0.3.0

- Added `MeshSceneAnchorStyle` and `MeshViewerStyle.sceneAnchor`.
- Added `MeshUpAxis` for files with Z up.
- Added `MeshUpAxis.automatic`, which picks `y` or `z` from the mesh's flat base. Anything not confident falls back to `y`. The default stays `MeshUpAxis.y`.
- Added `MeshUpAxisDetection` (`detectedUpAxis`, `confidence`, `isConfident`).
- Added `MeshViewerLoadedInformation.upAxisDetection` and `MeshViewerLoadedInformation.effectiveUpAxis`.
- Added `ToggleUpAxisCommand` and `MeshViewerController.upAxisOverride` to switch the up axis from an app button.
- Added `MeshViewerDelegate.onUpAxisDetected` and `MeshViewerDelegate.onEffectiveUpAxisChanged`.
- Added `MeshRotationPivot` to orbit around the box center or the base center.
- Added optional ground grid, ground shadow, axis gizmo and rotation pivot marker.
- Limited the orbit angle to 88 degrees while the ground grid or shadow is visible.
- The default style keeps the `0.2.0` look and behavior.
- Breaking: `MeshViewerCommand` gained `ToggleUpAxisCommand`, so exhaustive `switch` statements over it need a new case. `MeshViewerDelegate` gained `onUpAxisDetected` and `onEffectiveUpAxisChanged`, so classes that `implements` it must add them. Classes that use `with` or `extends` are unaffected.
- Added `MeshViewerController.effectiveCameraLimits`, the camera limits after the scene maximum angle.
- Added `MeshViewer.rotationPivotMarkerHideDelay`.
- On Flutter GPU, a translucent `meshColor` now blends over an opaque `backgroundColor`. Before, it punched through. Canvas already behaved this way.

## 0.2.0

- Added ASCII and binary PLY input support.
- Added vertex and face color support for PLY files.
- Added `MeshColorSource` for selecting style or file colors.
- Added `MeshFileColorKind` for reporting detected file color data.
- Added `MeshViewerLoadedInformation.fileColorKind`.

## 0.1.2

- Added public API documentation.
- Documented AndroidManifest.xml and Info.plist GPU setup.

## 0.1.1

- Added ViniciusVicco to the collaborators list.

## 0.1.0

- Initial public package release.
- Added native STL rendering with Flutter GPU.
- Added Canvas fallback when GPU rendering is unavailable.
- Added camera commands and `MeshViewerDelegate` callbacks.
