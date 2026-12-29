import 'dart:io';

import 'package:flutter_atlas/flutter_atlas.dart';

/// Scans a Flutter project directory and writes an offline HTML project map.
Future<void> main(List<String> args) async {
  final projectDir = args.isNotEmpty ? args.first : '.';
  final atlas = await scanProject(projectDir);

  final screens = (atlas.map['screens'] as List?)?.length ?? 0;
  final apis = (atlas.map['api'] as List?)?.length ?? 0;
  stdout.writeln(
    'Scanned ${atlas.meta.name}: $screens screens, $apis API calls, '
    '${atlas.findings.length} findings.',
  );

  final html = renderHtml(atlas, projectRoot: Directory(projectDir).absolute.path);
  final outFile = File('.flutter_atlas/atlas.html');
  outFile.parent.createSync(recursive: true);
  outFile.writeAsStringSync(html);
  stdout.writeln('Wrote ${outFile.path}.');
}
