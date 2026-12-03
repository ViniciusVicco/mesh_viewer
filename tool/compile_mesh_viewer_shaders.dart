import 'dart:convert';
import 'dart:io';

Future<void> main() async {
  final packageDirectory = File(Platform.script.toFilePath()).parent.parent;
  final shadersDirectoryPath = '${packageDirectory.path}/shaders';
  final flutterSdkDirectory = locateFlutterSdkDirectory(packageDirectory);
  if (flutterSdkDirectory == null) {
    stderr.writeln(
      'Flutter SDK not found. Set FLUTTER_ROOT or keep .fvm/flutter_sdk at the monorepo root.',
    );
    exit(2);
  }
  final engineArtifactsDirectoryPath =
      '${flutterSdkDirectory.path}/bin/cache/artifacts/engine/${hostEngineArtifactsFolderName()}';
  final impellercPath =
      '$engineArtifactsDirectoryPath/impellerc${Platform.isWindows ? '.exe' : ''}';
  if (!File(impellercPath).existsSync()) {
    stderr.writeln(
      'impellerc not found at $impellercPath. Run "flutter precache" first.',
    );
    exit(2);
  }

  final shaderBundleSpecification =
      jsonDecode(
            File(
              '$shadersDirectoryPath/mesh_viewer.shaderbundle.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  final shaderBundleSpecificationWithAbsolutePaths = {
    for (final shaderEntry in shaderBundleSpecification.entries)
      shaderEntry.key: {
        ...(shaderEntry.value as Map<String, dynamic>),
        'file': File(
          '$shadersDirectoryPath/${(shaderEntry.value as Map<String, dynamic>)['file']}',
        ).absolute.path.replaceAll(r'\', '/'),
      },
  };

  final impellercResult = await Process.run(impellercPath, [
    '--sl=$shadersDirectoryPath/mesh_viewer.shaderbundle',
    '--shader-bundle=${jsonEncode(shaderBundleSpecificationWithAbsolutePaths)}',
    '--include=$engineArtifactsDirectoryPath/shader_lib',
  ]);
  stdout.write(impellercResult.stdout);
  stderr.write(impellercResult.stderr);
  stdout.writeln('impellerc exit code: ${impellercResult.exitCode}');
  exit(impellercResult.exitCode);
}

Directory? locateFlutterSdkDirectory(Directory packageDirectory) {
  final flutterRootPath = Platform.environment['FLUTTER_ROOT'];
  if (flutterRootPath != null && Directory(flutterRootPath).existsSync()) {
    return Directory(flutterRootPath);
  }
  final monorepoFvmSdkDirectory = Directory(
    '${packageDirectory.path}/../../.fvm/flutter_sdk',
  );
  if (monorepoFvmSdkDirectory.existsSync()) {
    return Directory(monorepoFvmSdkDirectory.resolveSymbolicLinksSync());
  }
  return null;
}

String hostEngineArtifactsFolderName() {
  if (Platform.isWindows) return 'windows-x64';
  if (Platform.isMacOS) return 'darwin-x64';
  return 'linux-x64';
}
