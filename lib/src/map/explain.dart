/// Says, for every call on one line, what the scanner makes of it and, when it
/// makes nothing of it, what to put in the configuration.
library;

import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import '../ir/ir_extractor.dart';
import '../scan/parsed_sources.dart';
import '../types/analysis.dart';
import '../types/known_types.dart';
import 'adapter_match.dart';
import 'api_calls.dart';
import 'ir_types.dart';
import 'nav_calls.dart';
import 'sinks.dart';
import 'routes/route_table.dart';
import 'state_holders.dart';
import 'storage.dart';
import 'symbol_index.dart';

/// The line cannot be explained: the path or the line number is wrong.
class ExplainException implements Exception {
  /// Creates an error shown to the user as [message].
  const ExplainException(this.message);

  /// What is wrong and how to put it right.
  final String message;

  @override
  String toString() => message;
}

/// A place in the project.
typedef SourceRef = ({String file, int line});

/// One call of the explained line.
class CallExplanation {
  /// Creates the explanation of one call.
  const CallExplanation({
    required this.source,
    this.receiverType,
    this.declaration,
    this.category,
    this.adapter,
    this.reason,
    this.suggestion,
  });

  /// The call as written, shortened.
  final String source;

  /// The type the call runs on, when it can be read.
  final String? receiverType;

  /// The project declaration the call resolves to.
  final SourceRef? declaration;

  /// `navigation`, `api`, `storage` or `state`; `null` when nothing claimed it.
  final String? category;

  /// The configured adapter that claimed it, as `Type.member`.
  final String? adapter;

  /// Why nothing claimed it, or what is missing from the claim.
  final String? reason;

  /// The `call:` to configure for a missed helper.
  final String? suggestion;

  /// The explanation as JSON; empty values are left out.
  Map<String, Object?> toJson() => {
    'call': source,
    'receiverType': ?receiverType,
    'declaration': ?switch (declaration) {
      final at? => {'file': at.file, 'line': at.line},
      null => null,
    },
    'category': ?category,
    'adapter': ?adapter,
    'reason': ?reason,
    'suggestion': ?suggestion,
  };
}

/// What the scanner makes of one line.
class LineExplanation {
  /// Creates the explanation of [line] in [file].
  const LineExplanation({
    required this.file,
    required this.line,
    required this.calls,
  });

  /// Project-relative path.
  final String file;

  /// 1-based line.
  final int line;

  /// The calls written on the line, in source order.
  final List<CallExplanation> calls;

  /// The explanation as JSON.
  Map<String, Object?> toJson() => {
    'file': file,
    'line': line,
    'calls': [for (final call in calls) call.toJson()],
  };
}

/// Explains [line] of [file], a path relative to [projectRoot].
///
/// Reads files only. Throws [ExplainException] for a path outside the
/// project's hand-written `lib/` code or a line the file does not have.
/// [redact] is applied to the source of a call before it is shortened.
LineExplanation explainLine({
  required String projectRoot,
  required String file,
  required int line,
  ProjectAdapters adapters = const ProjectAdapters(),
  String Function(String source)? redact,
}) {
  final path = _checkedPath(projectRoot, file);
  final sources = ParsedSources.load(projectRoot);
  final analysis = Analysis.load(projectRoot, sources: sources);
  final unit = analysis.project.units.where((u) => u.path == path).firstOrNull;
  if (unit == null) {
    throw ExplainException(
      '$path is not read by the scanner: only hand-written Dart files under '
      'lib/ are.',
    );
  }
  final lineCount = unit.lineInfo.lineCount;
  if (line < 1 || line > lineCount) {
    throw ExplainException('$path has lines 1 to $lineCount, not $line.');
  }
  final explainer = _Explainer(
    analysis,
    AdapterMatcher(analysis, adapters),
    _claims(projectRoot, sources, analysis, adapters),
    redact ?? (source) => source,
  );
  return LineExplanation(
    file: path,
    line: line,
    calls: [
      for (final call in analysis.calls.calls)
        if (identical(call.unit, unit) && _isOn(call, line))
          explainer.explain(call),
    ],
  );
}

/// The project-relative form of [file], refusing anything outside the project.
String _checkedPath(String root, String file) {
  final path = p.posix.normalize(file.replaceAll(r'\', '/'));
  if (p.posix.isAbsolute(path) ||
      p.isAbsolute(file) ||
      path.split('/').contains('..')) {
    throw ExplainException('Pass a path inside the project, not "$file".');
  }
  final onDisk = File(p.join(root, path));
  if (!onDisk.existsSync()) {
    throw ExplainException('There is no file "$path" in the project.');
  }
  final realRoot = Directory(root).resolveSymbolicLinksSync();
  if (!p.isWithin(realRoot, onDisk.resolveSymbolicLinksSync())) {
    throw ExplainException('"$path" is a link that leaves the project.');
  }
  return path;
}

/// Whether the call starts on [line] or names its method there.
bool _isOn(Call call, int line) {
  final node = call.node;
  return call.line == line ||
      node is MethodInvocation && call.unit.lineOf(node.methodName) == line;
}

/// The nodes each category reports its facts at.
typedef _Claims = ({
  Set<AstNode> navigation,
  Set<AstNode> unreadable,
  Set<AstNode> api,
  Set<AstNode> storage,
});

_Claims _claims(
  String root,
  ParsedSources sources,
  Analysis analysis,
  ProjectAdapters adapters,
) {
  final ir = extractIr(root, sources: sources);
  final index = SymbolIndex.build(parseIrFiles(ir));
  extractProviders(index);
  final matcher = AdapterMatcher(analysis, adapters);
  final api = <AstNode>{};
  final storage = <AstNode>{};
  extractApiCalls(index, analysis, adapters: matcher, claimed: api);
  extractStorageOps(index, analysis, adapters: matcher, claimed: storage);
  final sites = findNavigation(
    analysis,
    RouteTable.build(analysis),
    matcher,
  ).sites;
  return (
    navigation: {for (final site in sites) site.at},
    unreadable: {
      for (final site in sites)
        if (site.targets.isEmpty) site.at,
    },
    api: api,
    storage: storage,
  );
}

/// Types whose members are never a project's helpers.
const Set<String> _coreTypes = {
  'String', 'int', 'double', 'num', 'bool', 'List', 'Map', 'Set', //
  'Iterable', 'Object', 'Future', 'Stream', 'DateTime', 'Duration', 'Uri',
};

class _Explainer {
  _Explainer(this.analysis, this.matcher, this.claims, this.redact);

  final String Function(String source) redact;

  final Analysis analysis;
  final AdapterMatcher matcher;
  final _Claims claims;

  CallExplanation explain(Call call) {
    final type = call.constructed ?? _typeOf(call);
    final category = _category(call, type);
    final text = redact(call.node.toSource());
    return CallExplanation(
      source: text.length > 120 ? '${text.substring(0, 119)}…' : text,
      receiverType: call.constructed == null ? type : null,
      declaration: _declaration(call),
      category: category,
      adapter: category == null ? null : _adapter(call, category),
      reason: _reason(call, type, category),
      suggestion: category == null ? _suggestion(call, type) : null,
    );
  }

  /// The type shown for [call]. An unqualified call of a name the project does
  /// not declare is a member only when the superclass comes from outside lib/;
  /// otherwise it is a package's top-level function.
  String? _typeOf(Call call) {
    final type = matcher.calledType(call);
    if (receiverOf(call) != null ||
        analysis.resolver.lookup(call.name, call.node) != null) {
      return type;
    }
    final base = _outsideBase(type);
    return base == null || widgetBases.contains(base) || base == 'State'
        ? null
        : base;
  }

  /// The first superclass of [type] that is not declared in the project.
  String? _outsideBase(String? type) {
    final seen = <String>{};
    var name = type;
    while (name != null && seen.add(name)) {
      final cls = analysis.project.classNamed(name);
      if (cls == null) return name;
      name = cls.superclass?.name;
    }
    return null;
  }

  String? _category(Call call, String? type) {
    final node = call.node;
    if (claims.api.contains(node)) return 'api';
    if (claims.storage.contains(node)) return 'storage';
    if (claims.navigation.contains(node)) return 'navigation';
    return call.constructed == null && _isHolder(type) ? 'state' : null;
  }

  bool _isHolder(String? type) {
    final cls = analysis.project.classNamed(type);
    return cls != null &&
        holderKind(analysis.project, cls, matcher.adapters.states) != null;
  }

  String? _adapter(Call call, String category) {
    final name = switch (category) {
      'navigation' => matcher.navigation(call)?.call,
      'api' => matcher.api(call)?.call,
      'storage' => matcher.storage(call)?.call,
      _ => null,
    };
    return name?.toString();
  }

  SourceRef? _declaration(Call call) {
    if (call.constructed != null) {
      final cls = analysis.project.classNamed(call.constructed, call.unit);
      return cls == null ? null : (file: cls.unit.path, line: cls.line);
    }
    final target = analysis.calls.targets(call).firstOrNull;
    return target == null
        ? null
        : (file: target.unit.path, line: target.unit.lineOf(target.node));
  }

  String? _reason(Call call, String? type, String? category) {
    if (claims.unreadable.contains(call.node) && category == 'navigation') {
      return 'the destination cannot be read; it is listed in unres';
    }
    if (category != null) return null;
    if (matcher.inNavigationHelper(call.node) ||
        matcher.inApiHelper(call.node) ||
        matcher.inStorageHelper(call.node)) {
      return 'written inside an adapted helper, whose callers are reported';
    }
    if (call.constructed != null) return 'creates an object';
    if (analysis.calls.targets(call).isNotEmpty) {
      return 'runs project code, which is read where it is written';
    }
    if (type == null && call.target != null) {
      return 'the type of the receiver cannot be read';
    }
    return 'not a navigation, request or storage call the scanner knows';
  }

  String? _suggestion(Call call, String? type) {
    if (call.constructed != null || call.name == 'call') return null;
    if (type == null) return receiverOf(call) == null ? call.name : null;
    // Named after the class that declares it, so every subclass matches.
    final declaring =
        analysis.project.method(type, call.name)?.owner?.name ??
        _outsideBase(type);
    final owner = declaring == null || widgetBases.contains(declaring)
        ? type
        : declaring;
    return _coreTypes.contains(owner) ? null : '$owner.${call.name}';
  }
}
