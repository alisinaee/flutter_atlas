import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/src/ir/ir_extractor.dart';

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln(
      'Usage: dart run tool/dump_ir.dart <projectRoot> <out.json>',
    );
    exit(64);
  }

  final ir = extractIr(args[0]);
  final outFile = File(args[1]);
  outFile.parent.createSync(recursive: true);
  outFile.writeAsStringSync(jsonEncode(ir));
  stdout.writeln('${ir.length} files');
}
