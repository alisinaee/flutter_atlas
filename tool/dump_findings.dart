import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/health/health.dart';
import 'package:path/path.dart' as p;

const Map<String, String> _appDirs = {
  'shop': 'Flutter-TDD-Clean-Architecture-E-Commerce-App',
  'lichess': 'mobile',
  'wonderous': 'flutter-wonderous-app',
};

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln(
      'Usage: dart run tool/dump_findings.dart <shop|lichess|wonderous|all> [--json] [--rule=<id>]',
    );
    exitCode = 2;
    return;
  }

  final target = args.first;
  final asJson = args.contains('--json');
  final ruleFilter = args
      .where((a) => a.startsWith('--rule='))
      .map((a) => a.substring('--rule='.length))
      .firstOrNull;

  final apps = target == 'all' ? _appDirs.keys.toList() : [target];
  for (final app in apps) {
    if (!_appDirs.containsKey(app)) {
      stderr.writeln(
        'Unknown app "$app". Expected one of: ${_appDirs.keys.join(', ')}, all.',
      );
      exitCode = 2;
      return;
    }
  }

  for (final app in apps) {
    final findings = _runForApp(app, ruleFilter: ruleFilter);
    if (asJson) {
      stdout.writeln(
        const JsonEncoder.withIndent('  ').convert({
          'app': app,
          'count': findings.length,
          'findings': [for (final f in findings) f.toJson()],
        }),
      );
      continue;
    }

    stdout.writeln('=== $app (${findings.length} findings) ===');
    final byRule = <String, int>{};
    for (final f in findings) {
      byRule[f.rule] = (byRule[f.rule] ?? 0) + 1;
      stdout.writeln('[${f.severity.name}] ${f.rule}: ${f.title}');
      stdout.writeln('  ${f.detail}');
      if (f.fix != null) stdout.writeln('  Fix: ${f.fix}');
      final ev = f.evidence.map((e) => '${e.file}:${e.line}').join(', ');
      stdout.writeln('  Evidence: $ev');
    }
    if (byRule.isNotEmpty) {
      stdout.writeln('Summary by rule:');
      final keys = byRule.keys.toList()..sort();
      for (final k in keys) {
        stdout.writeln('  $k: ${byRule[k]}');
      }
    }
    stdout.writeln();
  }
}

List<Finding> _runForApp(String app, {String? ruleFilter}) {
  final root = Directory.current.path;
  final irPath = p.join(root, '.reference', 'golden', '$app.ir.json');
  final mapPath = p.join(root, '.reference', 'golden', '$app.map.json');
  final codePath = p.join(root, '.reference', 'golden', '$app.code.json');
  final projectRoot = p.join(root, '.reference', 'apps', _appDirs[app]!);

  final irRaw = jsonDecode(File(irPath).readAsStringSync()) as List<Object?>;
  final ir = [
    for (final item in irRaw)
      (item! as Map<Object?, Object?>).cast<String, Object?>(),
  ];
  final map =
      (jsonDecode(File(mapPath).readAsStringSync()) as Map<Object?, Object?>)
          .cast<String, Object?>();
  final code =
      (jsonDecode(File(codePath).readAsStringSync()) as Map<Object?, Object?>)
          .cast<String, Object?>();

  final context = RuleContext(
    ir: ir,
    map: map,
    code: code,
    projectRoot: projectRoot,
  );

  final findings = runRules(context);
  if (ruleFilter == null) return findings;
  return [
    for (final f in findings)
      if (f.rule == ruleFilter) f,
  ];
}
