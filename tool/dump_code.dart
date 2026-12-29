/// CLI tool to generate a code map JSON file from IR, map, and project root.
///
/// Usage: `dart run tool/dump_code.dart <ir.json> <map.json> <projectRoot> <out.json>`
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/src/code/code_map.dart';

void main(List<String> args) {
  if (args.length != 4) {
    stderr.writeln(
      'Usage: dart run tool/dump_code.dart <ir.json> <map.json> <projectRoot> <out.json>',
    );
    exitCode = 64;
    return;
  }

  final irPath = args[0];
  final mapPath = args[1];
  final projectRoot = args[2];
  final outPath = args[3];

  final rawIr = jsonDecode(File(irPath).readAsStringSync()) as List<Object?>;
  final ir = [
    for (final item in rawIr) Map<String, Object?>.from(item as Map),
  ];
  final map = Map<String, Object?>.from(
    jsonDecode(File(mapPath).readAsStringSync()) as Map,
  );

  final codeMap = buildCodeMap(ir: ir, map: map, projectRoot: projectRoot);

  final outFile = File(outPath);
  outFile.parent.createSync(recursive: true);
  outFile.writeAsStringSync(jsonEncode(codeMap));
}
