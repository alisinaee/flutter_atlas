import 'dart:io';

import 'package:flutter_atlas/flutter_atlas.dart';

/// Scans a Flutter project directory and writes an offline HTML project map.
Future<void> main(List<String> args) async {
  final projectDir = args.isNotEmpty ? args.first : '.';
  final atlas = await scanProject(projectDir);

  final view = AtlasView(atlas);
  stdout.writeln(
    'Scanned ${atlas.meta.name}: ${view.screens.length} screens, '
    '${view.apiCalls.length} API calls, ${view.findings.length} findings.',
  );

  // An architecture test: the domain layer does not import the data layer.
  for (final leak in view.imports) {
    if (leak.from.layer == 'domain' && leak.to.layer == 'data') {
      stderr.writeln('${leak.from.path} imports ${leak.to.path}');
      exitCode = 1;
    }
  }

  final html = renderHtml(
    atlas,
    projectRoot: Directory(projectDir).absolute.path,
  );
  final outFile = File('.flutter_atlas/atlas.html');
  outFile.parent.createSync(recursive: true);
  outFile.writeAsStringSync(html);
  stdout.writeln('Wrote ${outFile.path}.');
}
