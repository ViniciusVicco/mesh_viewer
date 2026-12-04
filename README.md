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
