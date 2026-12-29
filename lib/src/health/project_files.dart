import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'context.dart';

/// Questions about the project's files that several rules ask.
extension ProjectFiles on RuleContext {
  /// Whether the root `.gitignore` covers [path], which marks it as a file that
  /// is generated or added at build time. Negations are not honoured.
  bool isGitIgnored(String path) {
    final rules = readFile('.gitignore');
    if (rules == null) return false;
    final target = normalizeRelPath(path).replaceFirst(RegExp(r'/$'), '');
    for (var line in rules.split('\n')) {
      line = line.trim();
      if (line.isEmpty || line.startsWith('#') || line.startsWith('!')) {
        continue;
      }
      if (_ignorePattern(line).hasMatch(target)) return true;
    }
    return false;
  }

  /// Whether the call on [line] of [file] handles its own failure: it sits in a
  /// `try` with a `catch`, or passes an error handler.
  bool handlesFailure(String file, int line) {
    final parsed = parseFile(file);
    if (parsed == null) return false;
    final finder = _HandledLines(
      (offset) => parsed.lineInfo.getLocation(offset).lineNumber,
    );
    parsed.unit.accept(finder);
    return finder.ranges.any((r) => line >= r.$1 && line <= r.$2);
  }

  /// Source folders of the dependencies that are available on this machine.
  Map<String, String> get localPackageDirs {
    final dirs = <String, String>{};
    final config = readFile('.dart_tool/package_config.json');
    if (config != null) {
      try {
        final packages = asMap(jsonDecode(config))?['packages'];
        for (final package in asMapList(packages)) {
          final name = asString(package['name']);
          final uri = Uri.tryParse(asString(package['rootUri']) ?? '');
          if (name == null || uri == null) continue;
          final path = uri.scheme == 'file'
              ? uri.toFilePath()
              : p.normalize(p.join(projectRoot, '.dart_tool', uri.path));
          if (Directory(path).existsSync()) dirs[name] = path;
        }
      } on FormatException {
        // An invalid package config says nothing about dependencies.
      }
    }
    _addFromLockFile(dirs);
    return dirs;
  }

  void _addFromLockFile(Map<String, String> dirs) {
    final cache = resolvePubCacheDir();
    final lock = readFile('pubspec.lock');
    if (cache == null || lock == null) return;
    final Object? document;
    try {
      document = yamlToDart(loadYaml(lock));
    } on YamlException {
      return;
    }
    final packages = asMap(asMap(document)?['packages']) ?? const {};
    for (final entry in packages.entries) {
      final info = asMap(entry.value);
      final version = asString(info?['version']);
      if (info?['source'] != 'hosted' || version == null) continue;
      final url = asString(asMap(info?['description'])?['url']) ?? '';
      final uri = Uri.tryParse(url);
      var host = uri == null || uri.host.isEmpty ? 'pub.dev' : uri.host;
      if (uri != null && uri.hasPort) host = '$host%47${uri.port}';
      final path = p.join(cache, 'hosted', host, '${entry.key}-$version');
      if (Directory(path).existsSync()) dirs.putIfAbsent(entry.key, () => path);
    }
  }
}

/// Turns one `.gitignore` line into a pattern over project-relative paths.
RegExp _ignorePattern(String line) {
  var body = line.replaceFirst(RegExp(r'/$'), '');
  final anchored = body.contains('/');
  body = body.replaceFirst(RegExp(r'^/'), '');
  final pattern = body
      .split('**')
      .map(
        (part) => part
            .split('*')
            .map(RegExp.escape)
            .join('[^/]*')
            .replaceAll(r'\?', '[^/]'),
      )
      .join('.*');
  return RegExp('${anchored ? '^' : r'(^|/)'}$pattern(/|\$)');
}

class _HandledLines extends RecursiveAstVisitor<void> {
  _HandledLines(this.lineOf);

  final int Function(int offset) lineOf;
  final List<(int, int)> ranges = [];

  void _add(AstNode node) =>
      ranges.add((lineOf(node.offset), lineOf(node.end)));

  @override
  void visitTryStatement(TryStatement node) {
    if (node.catchClauses.isNotEmpty) _add(node.body);
    super.visitTryStatement(node);
  }

  @override
  void visitNamedArgument(NamedArgument node) {
    final name = node.name.lexeme;
    if (name == 'errorBuilder' || name == 'onError') _add(node.parent!.parent!);
    super.visitNamedArgument(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    if (name == 'catchError' || name == 'onError') _add(node);
    super.visitMethodInvocation(node);
  }
}
