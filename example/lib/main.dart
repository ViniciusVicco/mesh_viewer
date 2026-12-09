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
  Uint8List? pickedMeshBytes;
  String? pickedMeshFileName;
  MeshUpAxisDetection? upAxisDetection;
  MeshUpAxis? effectiveUpAxis;
  MeshSceneAnchorStyle exampleSceneAnchor = const MeshSceneAnchorStyle(
    rotationPivot: MeshRotationPivot.bottomCenter,
    showGroundGrid: true,
    showGroundShadow: true,
    showAxisGizmo: true,
    showRotationPivotMarker: true,
  );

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

  String get upAxisStatusText {
    final effectiveUpAxisName = effectiveUpAxis?.name.toUpperCase() ?? '-';
    final confidenceText =
        upAxisDetection?.confidence.toStringAsFixed(2) ?? '0.00';
    return 'Eixo: $effectiveUpAxisName · confiança $confidenceText';
  }

  Future<Uint8List> loadSelectedMeshBytes() async {
    final byteData = await rootBundle.load(selectedAssetPath);
    return byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
  }

  Future<void> pickMeshFile() async {
    final pickedFile = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['ply', 'stl'],
    );
    if (!mounted || pickedFile == null) return;

    try {
      final bytes = await pickedFile.readAsBytes();
      if (!mounted || bytes.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Não foi possível ler o arquivo 3D.')),
          );
        }
        return;
      }

      meshViewerController.resetCameraForNewSource();
      setState(() {
        pickedMeshBytes = bytes;
        pickedMeshFileName = pickedFile.name;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Falha ao ler o arquivo 3D: $error')),
      );
    }
  }

  void updateSceneAnchor(MeshSceneAnchorStyle sceneAnchor) {
    setState(() => exampleSceneAnchor = sceneAnchor);
  }

  void selectMesh(_ExampleMeshKind meshKind) {
    if (meshKind == selectedMeshKind && pickedMeshBytes == null) {
      return;
    }
    meshViewerController.resetCameraForNewSource();
    setState(() {
      pickedMeshBytes = null;
      pickedMeshFileName = null;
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
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilterChip(
                  label: const Text('Chão'),
                  selected: exampleSceneAnchor.showGroundGrid,
                  onSelected: (isSelected) => updateSceneAnchor(
                    exampleSceneAnchor.copyWith(showGroundGrid: isSelected),
                  ),
                ),
                FilterChip(
                  label: const Text('Sombra'),
                  selected: exampleSceneAnchor.showGroundShadow,
                  onSelected: (isSelected) => updateSceneAnchor(
                    exampleSceneAnchor.copyWith(showGroundShadow: isSelected),
                  ),
                ),
                FilterChip(
                  label: const Text('Eixos'),
                  selected: exampleSceneAnchor.showAxisGizmo,
                  onSelected: (isSelected) => updateSceneAnchor(
                    exampleSceneAnchor.copyWith(showAxisGizmo: isSelected),
                  ),
                ),
                FilterChip(
                  label: const Text('Pivô'),
                  selected: exampleSceneAnchor.showRotationPivotMarker,
                  onSelected: (isSelected) => updateSceneAnchor(
                    exampleSceneAnchor.copyWith(
                      showRotationPivotMarker: isSelected,
                    ),
                  ),
                ),
                SegmentedButton<MeshUpAxis>(
                  segments: const [
                    ButtonSegment(value: MeshUpAxis.y, label: Text('Y')),
                    ButtonSegment(value: MeshUpAxis.z, label: Text('Z')),
                    ButtonSegment(
                      value: MeshUpAxis.automatic,
                      label: Text('Auto'),
                    ),
                  ],
                  selected: {exampleSceneAnchor.upAxis},
                  onSelectionChanged: (selection) => updateSceneAnchor(
                    exampleSceneAnchor.copyWith(upAxis: selection.single),
                  ),
                ),
                SegmentedButton<MeshRotationPivot>(
                  segments: const [
                    ButtonSegment(
                      value: MeshRotationPivot.center,
                      label: Text('Centro'),
                    ),
                    ButtonSegment(
                      value: MeshRotationPivot.bottomCenter,
                      label: Text('Base'),
                    ),
                  ],
                  selected: {exampleSceneAnchor.rotationPivot},
                  onSelectionChanged: (selection) => updateSceneAnchor(
                    exampleSceneAnchor.copyWith(
                      rotationPivot: selection.single,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: pickMeshFile,
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Abrir arquivo 3D'),
                ),
                OutlinedButton.icon(
                  onPressed: meshViewerController.callbackForCommand(
                    const ToggleUpAxisCommand(),
                  ),
                  icon: const Icon(Icons.swap_vert),
                  label: const Text('Trocar eixo'),
                ),
                Text(
                  upAxisStatusText,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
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
                    (snapshot.data == null && pickedMeshBytes == null)) {
                  return const Center(child: CircularProgressIndicator());
                }
                final meshBytes = pickedMeshBytes ?? snapshot.data!;
                final fileName = pickedMeshFileName ?? selectedFileName;
                return MeshViewer(
                  source: MeshViewerSource.fileBytes(
                    meshBytes,
                    fileName: fileName,
                  ),
                  controller: meshViewerController,
                  delegate: this,
                  style: MeshViewerStyle(sceneAnchor: exampleSceneAnchor),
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
    setState(() {
      upAxisDetection = information.upAxisDetection;
      effectiveUpAxis = information.effectiveUpAxis;
    });
  }

  @override
  void onUpAxisDetected(MeshUpAxisDetection detection) {
    setState(() => upAxisDetection = detection);
  }

  @override
  void onEffectiveUpAxisChanged(MeshUpAxis effectiveUpAxis) {
    setState(() => this.effectiveUpAxis = effectiveUpAxis);
  }

  @override
  void dispose() {
    meshViewerController.dispose();
    super.dispose();
  }
}
