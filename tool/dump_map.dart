import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/src/map/map_builder.dart';
import 'package:flutter_atlas/src/scan/atlas_config.dart';

/// CLI helper that builds `<app>.map.json` from an IR JSON file and project
/// checkout.
///
/// Usage:
/// ```
/// dart run tool/dump_map.dart <ir.json> <projectRoot> <name> <repo>
///     <description> <out.json> [config.yaml]
/// ```
///
/// The optional configuration applies its `exclude` patterns and adapters.
void main(List<String> args) {
  if (args.length != 6 && args.length != 7) {
    stderr.writeln(
      'Usage: dart run tool/dump_map.dart '
      '<ir.json> <projectRoot> <name> <repo> <description> <out.json> '
      '[config.yaml]',
    );
    exitCode = 64;
    return;
  }

  final irPath = args[0];
  final projectRoot = args[1];
  final name = args[2];
  final repo = args[3];
  final description = args[4];
  final outPath = args[5];

  final decoded = jsonDecode(File(irPath).readAsStringSync());
  if (decoded is! List<Object?>) {
    stderr.writeln('Expected JSON array in $irPath');
    exitCode = 65;
    return;
  }

  final config = args.length == 7
      ? AtlasConfig.parse(File(args[6]).readAsStringSync())
      : AtlasConfig();
  for (final warning in config.warnings) {
    stderr.writeln('Warning: $warning');
  }
  final ir = <Map<String, Object?>>[
    for (final item in decoded)
      if (item is Map<Object?, Object?> && !config.isExcluded('${item['f']}'))
        {for (final e in item.entries) e.key.toString(): e.value},
  ];

  final map = buildMap(
    ir: ir,
    projectRoot: projectRoot,
    info: ProjectInfo(name: name, repo: repo, description: description),
    adapters: config.adapters,
  );

  final outFile = File(outPath);
  outFile.parent.createSync(recursive: true);
  final lines = <String>[
    for (final entry in map.entries)
      '${jsonEncode(entry.key)}:${jsonEncode(entry.value)}',
  ];
  outFile.writeAsStringSync('{\n${lines.join(',\n')}\n}');
}
