import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:mesh_viewer/src/failures/mesh_viewer_failure.dart';
import 'package:mesh_viewer/src/formats/mesh_file_format_resolver.dart';
import 'package:mesh_viewer/src/formats/mesh_file_reader.dart';
import 'package:mesh_viewer/src/formats/mesh_loading_limits.dart';
import 'package:mesh_viewer/src/formats/ply/ply_mesh_file_reader.dart';
import 'package:mesh_viewer/src/formats/stl/stl_mesh_file_reader.dart';
import 'package:mesh_viewer/src/geometry/area_weighted_vertex_normal_calculator.dart';
import 'package:mesh_viewer/src/geometry/face_color_vertex_splitter.dart';
import 'package:mesh_viewer/src/geometry/file_vertex_normal_validator.dart';
import 'package:mesh_viewer/src/geometry/indexed_triangle_mesh.dart';
import 'package:mesh_viewer/src/geometry/mesh_file_color_kind.dart';
import 'package:mesh_viewer/src/geometry/mesh_centering_transformer.dart';
import 'package:mesh_viewer/src/geometry/vertex_clustering_mesh_simplifier.dart';
import 'package:mesh_viewer/src/loading/mesh_loading_result.dart';
import 'package:mesh_viewer/src/scene/mesh_up_axis_detector.dart';

final class MeshFileLoader {
  const MeshFileLoader({
    this.meshFileReaders = const <MeshFileReader>[
      StlMeshFileReader(),
      PlyMeshFileReader(),
    ],
  });

  static const int defaultCanvasTriangleBudget = 150000;

  final List<MeshFileReader> meshFileReaders;

  Future<MeshLoadingResult> loadMeshFromFilePath(
    String filePath, {
    required MeshLoadingLimits loadingLimits,
    int? canvasTriangleBudget,
  }) {
    final meshFileReaders = this.meshFileReaders;
    return Isolate.run(
      () => loadMeshFromFilePathInCurrentIsolate(
        filePath,
        loadingLimits: loadingLimits,
        meshFileReaders: meshFileReaders,
        canvasTriangleBudget: canvasTriangleBudget,
      ),
    );
  }

  Future<MeshLoadingResult> loadMeshFromFileBytes(
    Uint8List fileBytes, {
    required String fileName,
    required MeshLoadingLimits loadingLimits,
    int? canvasTriangleBudget,
  }) {
    final meshFileReaders = this.meshFileReaders;
    return Isolate.run(
      () => loadMeshFromFileBytesInCurrentIsolate(
        fileBytes,
        fileName: fileName,
        loadingLimits: loadingLimits,
        meshFileReaders: meshFileReaders,
        canvasTriangleBudget: canvasTriangleBudget,
      ),
    );
  }

  Future<IndexedTriangleMesh> simplifyMeshForCanvas(
    IndexedTriangleMesh mesh, {
    required int canvasTriangleBudget,
  }) {
    return Isolate.run(
      () => const VertexClusteringMeshSimplifier().simplifyToTriangleBudget(
        mesh,
        maximumTriangleCount: canvasTriangleBudget,
      ),
    );
  }

  static MeshLoadingResult loadMeshFromFilePathInCurrentIsolate(
    String filePath, {
    required MeshLoadingLimits loadingLimits,
    required List<MeshFileReader> meshFileReaders,
    int? canvasTriangleBudget,
  }) {
    final processingStopwatch = Stopwatch()..start();
    return runPipelineCatchingFailures(() {
      final meshFile = File(filePath);
      if (!meshFile.existsSync()) {
        throw MeshFileNotFoundFailure(filePath: filePath);
      }
      final fileSizeInBytes = meshFile.lengthSync();
      throwWhenFileIsLargerThanLimit(fileSizeInBytes, loadingLimits);
      return processMeshFileBytes(
        meshFile.readAsBytesSync(),
        fileName: filePath,
        loadingLimits: loadingLimits,
        meshFileReaders: meshFileReaders,
        processingStopwatch: processingStopwatch,
        canvasTriangleBudget: canvasTriangleBudget,
      );
    });
  }

  static MeshLoadingResult loadMeshFromFileBytesInCurrentIsolate(
    Uint8List fileBytes, {
    required String fileName,
    required MeshLoadingLimits loadingLimits,
    required List<MeshFileReader> meshFileReaders,
    int? canvasTriangleBudget,
  }) {
    final processingStopwatch = Stopwatch()..start();
    return runPipelineCatchingFailures(() {
      throwWhenFileIsLargerThanLimit(fileBytes.length, loadingLimits);
      return processMeshFileBytes(
        fileBytes,
        fileName: fileName,
        loadingLimits: loadingLimits,
        meshFileReaders: meshFileReaders,
        processingStopwatch: processingStopwatch,
        canvasTriangleBudget: canvasTriangleBudget,
      );
    });
  }

  static MeshLoadingResult runPipelineCatchingFailures(
    MeshLoadingResult Function() runPipeline,
  ) {
    try {
      return runPipeline();
    } on MeshViewerFailure catch (failure) {
      return MeshLoadingFailed(failure: failure);
    } catch (error) {
      return MeshLoadingFailed(
        failure: CorruptedMeshFileFailure(reason: error.toString()),
      );
    }
  }

  static void throwWhenFileIsLargerThanLimit(
    int fileSizeInBytes,
    MeshLoadingLimits loadingLimits,
  ) {
    if (fileSizeInBytes > loadingLimits.maximumFileSizeInBytes) {
      throw MeshFileTooLargeFailure(
        fileSizeInBytes: fileSizeInBytes,
        maximumFileSizeInBytes: loadingLimits.maximumFileSizeInBytes,
      );
    }
  }

  static MeshLoadingResult processMeshFileBytes(
    Uint8List fileBytes, {
    required String fileName,
    required MeshLoadingLimits loadingLimits,
    required List<MeshFileReader> meshFileReaders,
    required Stopwatch processingStopwatch,
    int? canvasTriangleBudget,
  }) {
    final meshFileReader = MeshFileFormatResolver(
      meshFileReaders: meshFileReaders,
    ).resolveMeshFileReader(fileName: fileName, fileBytes: fileBytes);
    final readMesh = meshFileReader.readIndexedTriangleMesh(
      fileBytes,
      loadingLimits,
    );
    final fileColorKind = readMesh.hasTriangleColors
        ? MeshFileColorKind.faceColors
        : readMesh.hasVertexColors
        ? MeshFileColorKind.vertexColors
        : MeshFileColorKind.none;
    final areaWeightedVertexNormals = const AreaWeightedVertexNormalCalculator()
        .calculateVertexNormals(readMesh);
    if (areaWeightedVertexNormals.totalSurfaceArea == 0) {
      throw const EmptyMeshFileFailure();
    }
    final upAxisDetection = const MeshUpAxisDetector().detectUpAxis(readMesh);
    final vertexNormals =
        const FileVertexNormalValidator().normalizeWhenEveryNormalIsValid(
          readMesh.vertexNormals,
          vertexCount: readMesh.vertexCount,
        ) ??
        areaWeightedVertexNormals.vertexNormals;
    final splitMesh = const FaceColorVertexSplitter()
        .splitVerticesByTriangleColor(
          readMesh.copyWithVertexNormals(vertexNormals),
        );
    final centeredMesh = const MeshCenteringTransformer().centerMeshAtOrigin(
      splitMesh,
    );
    final displayedMesh = canvasTriangleBudget == null
        ? centeredMesh
        : const VertexClusteringMeshSimplifier().simplifyToTriangleBudget(
            centeredMesh,
            maximumTriangleCount: canvasTriangleBudget,
          );
    return MeshLoadingSuccess(
      mesh: displayedMesh,
      sourceTriangleCount: readMesh.triangleCount,
      fileColorKind: fileColorKind,
      upAxisDetection: upAxisDetection,
      processingDuration: processingStopwatch.elapsed,
    );
  }
}
