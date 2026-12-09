# mesh_viewer

Native Flutter 3D mesh viewer for STL and PLY files.

The package renders with Flutter GPU first. It falls back to Canvas when GPU rendering is unavailable or fails.

## Collaborators

- [ViniciusVicco](https://github.com/ViniciusVicco)
- [samuelhk0595](https://github.com/samuelhk0595)
- [djesusguimaraes](https://github.com/djesusguimaraes)

## Scope

`mesh_viewer` only renders the model and controls its camera.

The app supplies the model source. The package does not provide:

- FilePicker.
- File selection or storage.
- History.
- Sharing.
- Analytics.
- App-specific buttons.
- App-specific text or design.

This keeps the package small and easy to maintain.

## Supported input

The current release supports binary and ASCII STL, and ASCII and binary PLY.

The source can be provided by the app as bytes or a path.

The package does not choose or resolve files.

## Colors

`MeshColorSource` controls where the viewer gets its base color:

- `styleColor` always uses `MeshViewerStyle.meshColor`.
- `fileColorsWithStyleFallback` uses colors stored in the file when present and falls back to `MeshViewerStyle.meshColor` otherwise.

`MeshFileColorKind` identifies color data detected in a loaded file:

- `none` when no supported color data is present.
- `vertexColors` when the file stores one color per vertex.
- `faceColors` when the file stores one color per triangle.

The detected value is available through `MeshViewerLoadedInformation.fileColorKind`.

## Basic example

The app reads the file using its own code, then provides the bytes:

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:mesh_viewer/mesh_viewer.dart';

class BasicMeshViewerPage extends StatefulWidget {
  const BasicMeshViewerPage({super.key});

  @override
  State<BasicMeshViewerPage> createState() => _BasicMeshViewerPageState();
}

class _BasicMeshViewerPageState extends State<BasicMeshViewerPage>
    with MeshViewerDelegate {
  final meshViewerController = MeshViewerController();

  // Replace this with bytes loaded by your app.
  final meshSource = MeshViewerSource.fileBytes(
    Uint8List.fromList(utf8.encode('''
solid triangle
  facet normal 0 0 1
    outer loop
      vertex 0 0 0
      vertex 1 0 0
      vertex 0 1 0
    endloop
  endfacet
endsolid triangle
''')),
    fileName: 'triangle.stl',
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: MeshViewer(
        source: meshSource,
        controller: meshViewerController,
        delegate: this,
      ),
    );
  }

  @override
  void onMeshLoaded(MeshViewerLoadedInformation information) {
    debugPrint('Loaded ${information.sourceTriangleCount} triangles');
  }

  @override
  void dispose() {
    meshViewerController.dispose();
    super.dispose();
  }
}
```

## Camera commands

The app owns its buttons. The package exposes typed commands:

```dart
IconButton(
  onPressed: meshViewerController.callbackForCommand(
    const RotateCameraByStepCommand.left(),
  ),
  icon: const Icon(Icons.rotate_left),
)
```

`MeshViewerDelegate` lets the app observe loads, failures and commands.
It can also veto commands without adding app dependencies.

The default steps are five degrees for rotation and ten percent for zoom.

## Scene anchor

`MeshSceneAnchorStyle` adds spatial references around the mesh. It lives in `MeshViewerStyle.sceneAnchor`. Every option is off by default, so the viewer looks and behaves as in `0.2.0`.

```dart
MeshViewer(
  source: meshSource,
  style: MeshViewerStyle(
    sceneAnchor: MeshSceneAnchorStyle(
      upAxis: MeshUpAxis.y, // y | z | automatic
      rotationPivot: MeshRotationPivot.center, // center | bottomCenter
      showGroundGrid: false,
      showGroundShadow: false,
      showAxisGizmo: false,
      showRotationPivotMarker: false,
      groundGridColor: Color(0x33FFFFFF),
      groundShadowColor: Color(0x55000000),
      axisGizmoAlignment: Alignment.bottomLeft,
    ),
  ),
)
```

- `upAxis` selects the file axis that points up in the scene. `automatic` lets the viewer pick `y` or `z` from the mesh (see [Automatic up axis](#automatic-up-axis)).
- `rotationPivot` selects the point the camera orbits: the box center or the center of the base.
- The ground sits at the lowest point of the model along the up axis. It does not move with pan.
- The axis gizmo labels the axes of the file, colored X red, Y green and Z blue.
- The pivot marker shows while the camera moves and hides 400 ms after it stops. Camera commands do not show it.
- Changing `upAxis` or `rotationPivot` with a mesh loaded resets the camera and does not reload the mesh.
- `MeshViewerController.captureCurrentFrameAsPngBytes` includes background, ground and gizmo. It leaves out the pivot marker.

### Ground and camera limit

The ground is visible when `showGroundGrid` or `showGroundShadow` is true. While it is visible, the vertical orbit angle is limited to 88 degrees, so the camera never goes below the ground. The `bottom` camera command stops at this limit too.

`showAxisGizmo` and `showRotationPivotMarker` alone do not change the camera limits. Without the ground, the limits are the same as in `0.2.0`.

### Z-up files

3D printing STL files usually have Z pointing up. With the default `MeshUpAxis.y` they appear lying down and the orbit looks like it tumbles. Set `upAxis: MeshUpAxis.z` to rotate the model so the file Z axis points up. Coordinates in the public API, such as `MeshViewerController.setCameraTarget`, stay in file space.

### Automatic up axis

With `upAxis: MeshUpAxis.automatic` the viewer guesses which file axis points up from the mesh's flat base. The detection runs on the full mesh while the file is read, whatever `upAxis` is. Only the file's Y and Z axes are candidates.

| Step | Rule |
|---|---|
| Base tolerance | 0.5% of the box height on the axis, at least `1e-6` times the box diagonal |
| Flat-base triangle | All 3 vertices within the tolerance of the box minimum on the axis, and the absolute normal component on that axis at least 0.9 |
| Flat-base area | Sum of the areas of the flat-base triangles, per axis |
| Winner | The axis with the larger flat-base area |
| Confidence | `(winnerArea - otherArea) / winnerArea`, or `0` when both areas are `0` |
| Confident | Confidence at least 0.5 and winner area at least 1% of the box face area under that axis |

When the detection is not confident, for example with a cube or a sphere, the effective axis is `y`.

The detector compares flat areas, so a flat side larger than the base can win, even with confidence. Examples are tall boxes, pillars and flat-backed reliefs. When that happens, `ToggleUpAxisCommand` switches to the other axis.

The effective axis is the first of these that applies:

1. `MeshViewerController.upAxisOverride`, set by `ToggleUpAxisCommand`.
2. When `upAxis` is `automatic`: the detected axis if the detection is confident, otherwise `y`.
3. Otherwise: the `upAxis` of the style.

`ToggleUpAxisCommand` sets the override to the opposite of the current effective axis, so it works whatever `upAxis` is. It passes through the delegate veto like other commands. The override is cleared when the source changes or when `sceneAnchor.upAxis` changes. A toggle before the mesh loads is kept and applies once the mesh appears. Before the first load, the toggle assumes the current axis is `y`. Changing the effective axis resets the camera and does not reload the mesh.

```dart
OutlinedButton(
  onPressed: meshViewerController.callbackForCommand(
    const ToggleUpAxisCommand(),
  ),
  child: const Text('Switch up axis'),
)
```

`MeshViewerDelegate` reports the result after the frame, so calling `setState` inside the callbacks is safe:

- `onUpAxisDetected(MeshUpAxisDetection detection)` runs once per loaded mesh, just before `onMeshLoaded`. `detection` has `detectedUpAxis`, `confidence` and `isConfident`.
- `onEffectiveUpAxisChanged(MeshUpAxis effectiveUpAxis)` runs when a loaded mesh switches axis. It does not run for the initial load.

`MeshViewerLoadedInformation.upAxisDetection` and `MeshViewerLoadedInformation.effectiveUpAxis` hold the detection and the initial effective axis. `effectiveUpAxis` is always `y` or `z`.

## Renderers

| Preference | GPU available | GPU unavailable |
|---|---|---|
| `automatic` | Flutter GPU | Canvas fallback |
| `flutterGpu` | Flutter GPU | Typed failure |
| `canvas` | Canvas | Canvas |

The package keeps the same Dart API on Android and iOS.

## Platform setup

The app must add the Flutter GPU flag on each target platform.

### Android

Edit:

`android/app/src/main/AndroidManifest.xml`

Add this inside the existing `<application>` element:

```xml
<meta-data
    android:name="io.flutter.embedding.android.EnableFlutterGPU"
    android:value="true" />
```

Use the key exactly as shown.

Do not place it directly under `<manifest>`.

No extra Android permission is required by `mesh_viewer`.

### iOS

Edit:

`ios/Runner/Info.plist`

Add these entries inside the root `<dict>` element:

```xml
<key>FLTEnableFlutterGPU</key>
<true/>
```

The `GPU` letters must remain uppercase.

Do not use `FLTEnableFlutterGpu`.

No camera, photo or network permission is required.

### Fallback

Without the platform flag, Canvas fallback remains available.

The package does not require WebView, network access or native plugins.

## Limits

- Maximum file size: 200 MB.
- Maximum source triangles: 5,000,000.
- Canvas budget: 150,000 triangles.
- Maximum render side: 2,048 pixels.

## Example asset

The included example opens `example/assets/ceramic-pot-100mm.stl`.

It is a binary STL with 3,592 triangles.

Its license note is in `example/assets/README.md`.

The example uses no FilePicker.

## Future formats

The package keeps format reading behind internal reader interfaces.

Future readers can add formats such as `.3MF`, `.obj` and `.off`.

Community suggestions can guide future format support.

## Rebuild shaders

The committed shader bundle matches Flutter 3.47.9.

Rebuild it after upgrading Flutter:

```bash
dart run tool/compile_mesh_viewer_shaders.dart
```

## License

MIT. See `LICENSE`.
