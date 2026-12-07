import 'package:file_picker/file_picker.dart';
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
  Uint8List? pickedPlyBytes;
  String? pickedPlyFileName;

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

  Future<void> pickPlyFile() async {
    final pickedFile = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['ply'],
    );
    if (!mounted || pickedFile == null) return;

    try {
      final bytes = await pickedFile.readAsBytes();
      if (!mounted || bytes.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Não foi possível ler o arquivo PLY.')),
          );
        }
        return;
      }

      meshViewerController.resetCameraForNewSource();
      setState(() {
        pickedPlyBytes = bytes;
        pickedPlyFileName = pickedFile.name;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Falha ao ler o arquivo PLY: $error')),
      );
    }
  }

  void selectMesh(_ExampleMeshKind meshKind) {
    if (meshKind == selectedMeshKind && pickedPlyBytes == null) {
      return;
    }
    meshViewerController.resetCameraForNewSource();
    setState(() {
      pickedPlyBytes = null;
      pickedPlyFileName = null;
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
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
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
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton.icon(
              onPressed: pickPlyFile,
              icon: const Icon(Icons.upload_file),
              label: const Text('Abrir arquivo .ply'),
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
                    (snapshot.data == null && pickedPlyBytes == null)) {
                  return const Center(child: CircularProgressIndicator());
                }
                final meshBytes = pickedPlyBytes ?? snapshot.data!;
                final fileName = pickedPlyFileName ?? selectedFileName;
                return MeshViewer(
                  source: MeshViewerSource.fileBytes(
                    meshBytes,
                    fileName: fileName,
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
