import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mesh_viewer/mesh_viewer.dart';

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
  late final Future<Uint8List> ceramicPotStlBytes = loadCeramicPotStlBytes();

  Future<Uint8List> loadCeramicPotStlBytes() async {
    final byteData = await rootBundle.load('assets/ceramic-pot-100mm.stl');
    return byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('mesh_viewer')),
      body: FutureBuilder<Uint8List>(
        future: ceramicPotStlBytes,
        builder: (context, snapshot) {
          final stlBytes = snapshot.data;
          if (stlBytes == null) {
            if (snapshot.hasError) {
              return Center(child: Text('${snapshot.error}'));
            }
            return const Center(child: CircularProgressIndicator());
          }
          return MeshViewer(
            source: MeshViewerSource.fileBytes(
              stlBytes,
              fileName: 'ceramic-pot-100mm.stl',
            ),
            controller: meshViewerController,
            delegate: this,
          );
        },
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
      'Loaded ${information.sourceTriangleCount} source triangles.',
    );
  }

  @override
  void dispose() {
    meshViewerController.dispose();
    super.dispose();
  }
}
