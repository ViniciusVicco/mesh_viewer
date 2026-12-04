import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mesh_viewer/mesh_viewer.dart';

enum _ExampleMeshKind { stl, plyVertex, plyFace }

void main() {
  runApp(const MeshViewerExampleApp());
}

class MeshViewerExampleApp extends StatelessWidget {
  const MeshViewerExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'mesh_viewer example',
      theme: ThemeData.dark(),
      home: const BasicMeshViewerPage(),
    );
  }
}

class BasicMeshViewerPage extends StatefulWidget {
  const BasicMeshViewerPage({super.key});

  @override
  State<BasicMeshViewerPage> createState() => _BasicMeshViewerPageState();
}

class _BasicMeshViewerPageState extends State<BasicMeshViewerPage>
    with MeshViewerDelegate {
  final MeshViewerController meshViewerController = MeshViewerController();
  _ExampleMeshKind selectedMeshKind = _ExampleMeshKind.stl;
  late Future<Uint8List> selectedMeshBytes = loadSelectedMeshBytes();

  String get selectedAssetPath => switch (selectedMeshKind) {
    _ExampleMeshKind.stl => 'assets/ceramic-pot-100mm.stl',
    _ExampleMeshKind.plyVertex => 'assets/ceramic-pot-100mm-vertex-colors.ply',
    _ExampleMeshKind.plyFace => 'assets/ceramic-pot-100mm-face-colors.ply',
  };

  String get selectedFileName => switch (selectedMeshKind) {
    _ExampleMeshKind.stl => 'ceramic-pot-100mm.stl',
    _ExampleMeshKind.plyVertex => 'ceramic-pot-100mm-vertex-colors.ply',
    _ExampleMeshKind.plyFace => 'ceramic-pot-100mm-face-colors.ply',
  };

  Future<Uint8List> loadSelectedMeshBytes() async {
    final byteData = await rootBundle.load(selectedAssetPath);
    return byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
  }

  void selectMesh(_ExampleMeshKind meshKind) {
    if (meshKind == selectedMeshKind) {
      return;
    }
    meshViewerController.resetCameraForNewSource();
    setState(() {
      selectedMeshKind = meshKind;
      selectedMeshBytes = loadSelectedMeshBytes();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('mesh_viewer')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<_ExampleMeshKind>(
              segments: const [
                ButtonSegment(value: _ExampleMeshKind.stl, label: Text('STL')),
                ButtonSegment(
                  value: _ExampleMeshKind.plyVertex,
                  label: Text('PLY vertex'),
                ),
                ButtonSegment(
                  value: _ExampleMeshKind.plyFace,
                  label: Text('PLY face'),
                ),
              ],
              selected: {selectedMeshKind},
              onSelectionChanged: (selection) {
                selectMesh(selection.single);
              },
            ),
          ),
          Expanded(
            child: FutureBuilder<Uint8List>(
              future: selectedMeshBytes,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('${snapshot.error}'));
                }
                if (snapshot.connectionState != ConnectionState.done ||
                    snapshot.data == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                return MeshViewer(
                  source: MeshViewerSource.fileBytes(
                    snapshot.data!,
                    fileName: selectedFileName,
                  ),
                  controller: meshViewerController,
                  delegate: this,
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: meshViewerController.callbackForCommand(
          const ResetCameraCommand(),
        ),
        child: const Icon(Icons.refresh),
      ),
    );
  }

  @override
  void onMeshLoaded(MeshViewerLoadedInformation information) {
    debugPrint(
      'Loaded ${information.sourceTriangleCount} source triangles '
      'with ${information.fileColorKind}.',
    );
  }

  @override
  void dispose() {
    meshViewerController.dispose();
    super.dispose();
  }
}
