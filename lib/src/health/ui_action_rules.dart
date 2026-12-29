import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../atlas.dart';
import 'context.dart';
import 'health.dart';

/// Reports user actions that reach a `throw UnimplementedError` or TODO throw.
class ActionUnimplementedRule extends Rule {
  const ActionUnimplementedRule();

  @override
  String get id => 'action-unimplemented';

  @override
  String get summary =>
      'A user action reaches code that throws UnimplementedError or a TODO error.';

  static bool _isUnimplementedThrow(String expr) {
    final trimmed = expr.trim();
    if (trimmed.startsWith('UnimplementedError')) return true;
    return RegExp(r'\bTODO\b', caseSensitive: false).hasMatch(trimmed);
  }

  @override
  Iterable<Finding> run(RuleContext context) {
    final grouped = <String, _UnimplementedTarget>{};

    // 1. Walk traced trigger call trees from `map['trig']`.
    for (final trig in context.triggers) {
      final trace = asMap(trig['tr']);
      if (trace == null) continue;
      final widget = asString(trig['w']) ?? 'UI';
      final trigFile = asString(trig['f']);
      final trigLine = asInt(trig['l']);
      _walkTrace(trace, const [], (node, path) {
        final cls = asString(node['c']) ?? '';
        final method = asString(node['m']) ?? '';
        final file = asString(node['f']);
        final line = asInt(node['l']) ?? 1;
        if (file == null || file.isEmpty) return;
        final key = '$cls.$method|$file:$line';
        final target = grouped.putIfAbsent(
          key,
          () => _UnimplementedTarget(
            label: cls.isNotEmpty ? '$cls.$method' : method,
            file: file,
            line: line,
            path: path,
          ),
        );
        target.evidence.add(Evidence(file, line));
        if (trigFile != null && trigLine != null && trigLine >= 1) {
          target.evidence.add(Evidence(trigFile, trigLine));
          target.triggers.add('$widget:$trigLine');
        }
      });
    }

    // 2. Also inspect direct UI callbacks in IR that throw UnimplementedError / TODO.
    for (final file in context.ir) {
      final filePath = asString(file['f']) ?? '';
      for (final cls in asMapList(file['classes'])) {
        final clsName = asString(cls['n']) ?? '';
        for (final method in asMapList(cls['m'])) {
          final methodName = asString(method['n']) ?? '';
          for (final op in asMapList(method['ops'])) {
            if (asString(op['n']) != '#throw') continue;
            final thrown = asString(op['s']) ?? '';
            if (!_isUnimplementedThrow(thrown)) continue;
            final onCb = asString(op['on']) ?? '';
            if (!_isUserActionCallback(onCb)) continue;
            final line = asInt(op['l']) ?? 1;
            final key = '$clsName.$methodName|$filePath:$line';
            final target = grouped.putIfAbsent(
              key,
              () => _UnimplementedTarget(
                label: '$clsName.$methodName',
                file: filePath,
                line: line,
                path: [onCb],
              ),
            );
            target.evidence.add(Evidence(filePath, line));
            target.triggers.add('$onCb:$line');
          }
        }
      }
    }

    final findings = <Finding>[];
    for (final item in grouped.values) {
      final triggerSummary = item.triggers.isEmpty
          ? ''
          : ' Reached from ${item.triggers.take(4).join(', ')}.';
      final pathSummary = item.path.isEmpty
          ? ''
          : ' Path: ${item.path.join(' -> ')}.';
      findings.add(
        Finding(
          rule: id,
          severity: Severity.bug,
          title: '${item.label} is reachable from the UI but not implemented',
          detail:
              'It throws UnimplementedError or a TODO error when triggered.'
              '$triggerSummary$pathSummary',
          evidence: dedupeEvidence(item.evidence),
          fix:
              'Implement ${item.label} or disable the UI action that triggers it.',
        ),
      );
    }
    return findings;
  }

  void _walkTrace(
    Map<String, Object?> node,
    List<String> prefix,
    void Function(Map<String, Object?> node, List<String> path) onFound,
  ) {
    final cls = asString(node['c']) ?? '';
    final method = asString(node['m']) ?? '';
    final step = cls.isNotEmpty ? '$cls.$method' : method;
    final nextPath = [...prefix, if (step.isNotEmpty) step];

    for (final child in asMapList(node['ch'])) {
      final thrown = asString(child['throw']);
      if (thrown != null && _isUnimplementedThrow(thrown)) {
        final throwLine = asInt(child['l']);
        final targetNode = throwLine != null ? {...node, 'l': throwLine} : node;
        onFound(targetNode, nextPath);
      }
      if (child.containsKey('ch')) {
        _walkTrace(child, nextPath, onFound);
      }
    }
  }

  static bool _isUserActionCallback(String onCb) {
    if (onCb.isEmpty) return false;
    final dot = onCb.lastIndexOf('.');
    final cb = dot >= 0 ? onCb.substring(dot + 1) : onCb;
    return const {
      'onPressed',
      'onTap',
      'onLongPress',
      'onDoubleTap',
      'onSubmitted',
      'onClick',
      'onChanged',
    }.contains(cb);
  }
}

class _UnimplementedTarget {
  _UnimplementedTarget({
    required this.label,
    required this.file,
    required this.line,
    required this.path,
  });

  final String label;
  final String file;
  final int line;
  final List<String> path;
  final Set<String> triggers = {};
  final List<Evidence> evidence = [];
}

/// Reports interactive widget callbacks passed an empty closure like `onPressed: () {}`.
class EmptyHandlerRule extends Rule {
  const EmptyHandlerRule();

  @override
  String get id => 'empty-handler';

  @override
  String get summary =>
      'An interactive widget callback is an empty function body that does nothing when triggered.';

  static const Set<String> _actionCallbacks = {
    'onPressed',
    'onTap',
    'onLongPress',
    'onDoubleTap',
    'onChanged',
    'onSubmitted',
    'onClick',
  };

  /// Widgets where an empty `onTap: () {}` is commonly used intentionally to
  /// absorb pointer events (e.g. blocking taps from reaching a parent overlay).
  static const Set<String> _tapAbsorberWidgets = {'GestureDetector', 'InkWell'};

  static final RegExp _emptyFnIrPattern = RegExp(
    r'^\([^)]*\)\s*(?:async\s*)?\{\s*\}$',
  );

  @override
  Iterable<Finding> run(RuleContext context) {
    final hitsByFile = <String, List<_EmptyHandlerHit>>{};

    for (final file in context.ir) {
      final filePath = asString(file['f']) ?? '';
      if (filePath.isEmpty) continue;

      final parsed = context.parseFile(filePath);
      if (parsed != null) {
        final visitor = _EmptyHandlerAstVisitor(
          filePath: filePath,
          lineInfo: parsed.lineInfo,
          source: context.readFile(filePath) ?? '',
        );
        parsed.unit.accept(visitor);
        visitor.hits.removeWhere((h) => context.isUnusedClass(h.owner));
        if (visitor.hits.isNotEmpty) {
          hitsByFile[filePath] = visitor.hits;
        }
      } else {
        final irHits = _scanFileIr(file, filePath);
        if (irHits.isNotEmpty) {
          hitsByFile[filePath] = irHits;
        }
      }
    }

    final findings = <Finding>[];
    for (final entry in hitsByFile.entries) {
      final filePath = entry.key;
      final hits = entry.value;
      final evidence = dedupeEvidence([
        for (final h in hits) Evidence(filePath, h.line),
      ]);
      final labels = hits.map((h) => '${h.widget}.${h.callback}').toSet();
      final count = evidence.length;
      findings.add(
        Finding(
          rule: id,
          severity: Severity.risk,
          title: count == 1
              ? '${hits.first.widget}.${hits.first.callback} has an empty handler'
              : '$count interactive handlers in ${_shortName(filePath)} are empty',
          detail:
              '${labels.take(4).join(', ')} '
              '${labels.length == 1 ? 'uses' : 'use'} an empty closure () {}, '
              'so tapping or interacting with the control performs no action.',
          evidence: evidence,
          fix:
              'Implement the callback or pass null to show the control as disabled.',
        ),
      );
    }
    return findings;
  }

  List<_EmptyHandlerHit> _scanFileIr(
    Map<String, Object?> file,
    String filePath,
  ) {
    final hits = <_EmptyHandlerHit>[];
    void scanOps(List<Map<String, Object?>> ops) {
      for (final op in ops) {
        final widget = asString(op['n']) ?? '';
        final line = asInt(op['l']) ?? 1;
        final named = asMap(op['na']);
        if (named == null) continue;
        for (final entry in named.entries) {
          if (!_actionCallbacks.contains(entry.key)) continue;
          if (entry.key == 'onTap' && _tapAbsorberWidgets.contains(widget)) {
            continue;
          }
          final val = asString(entry.value)?.trim() ?? '';
          if (_emptyFnIrPattern.hasMatch(val)) {
            hits.add(_EmptyHandlerHit(widget, entry.key, line));
          }
        }
      }
    }

    for (final cls in asMapList(file['classes'])) {
      for (final m in asMapList(cls['m'])) {
        scanOps(asMapList(m['ops']));
      }
    }
    for (final fn in asMapList(file['funcs'])) {
      scanOps(asMapList(fn['ops']));
    }
    return hits;
  }

  String _shortName(String path) => path.split('/').last;
}

class _EmptyHandlerHit {
  const _EmptyHandlerHit(this.widget, this.callback, this.line, {this.owner});

  /// The class that builds the control, when known from source.
  final String? owner;

  final String widget;
  final String callback;
  final int line;
}

class _EmptyHandlerAstVisitor extends RecursiveAstVisitor<void> {
  _EmptyHandlerAstVisitor({
    required this.filePath,
    required this.lineInfo,
    required this.source,
  });

  final String filePath;
  final dynamic lineInfo;
  final String source;
  final List<_EmptyHandlerHit> hits = [];

  @override
  void visitNamedArgument(NamedArgument node) {
    final cbName = node.name.lexeme;
    if (EmptyHandlerRule._actionCallbacks.contains(cbName)) {
      final expr = node.argumentExpression;
      if (expr is FunctionExpression && expr.body is BlockFunctionBody) {
        final block = (expr.body as BlockFunctionBody).block;
        if (block.statements.isEmpty && _isUnexplainedEmpty(block)) {
          final widget = _enclosingCallName(node);
          // Skip GestureDetector/InkWell `onTap: () {}` which is a common
          // Flutter idiom to swallow taps on an inner overlay.
          if (widget != null &&
              !(cbName == 'onTap' &&
                  EmptyHandlerRule._tapAbsorberWidgets.contains(widget)) &&
              !_isPrivateTapWrapper(widget, cbName) &&
              !_isDismissAction(node) &&
              !_isOptionalTextCallback(node, widget, cbName)) {
            final line = lineInfo.getLocation(node.offset).lineNumber as int;
            final owner = node.thisOrAncestorOfType<ClassDeclaration>();
            hits.add(
              _EmptyHandlerHit(
                widget,
                cbName,
                line,
                owner: owner?.namePart.typeName.lexeme,
              ),
            );
          }
        }
      }
    }
    super.visitNamedArgument(node);
  }

  /// A private widget's `onTap: () {}` only switches on the widget's own
  /// styling; the real taps are handled by its children.
  bool _isPrivateTapWrapper(String widget, String callback) =>
      callback == 'onTap' && widget.startsWith('_');

  /// A text field keeps its own text, so ignoring its callbacks loses nothing.
  bool _isOptionalTextCallback(
    NamedArgument node,
    String widget,
    String callback,
  ) {
    if (callback != 'onChanged' && callback != 'onSubmitted') return false;
    if (RegExp(r'Text\w*Field|SearchBar').hasMatch(widget)) return true;
    final arguments = node.parent;
    return arguments is ArgumentList &&
        arguments.arguments.any(
          (a) =>
              a is NamedArgument &&
              a.name.lexeme.toLowerCase().endsWith('controller'),
        );
  }

  /// Cancel, close and dismiss actions need no code: the framework or sheet
  /// closes itself after the callback runs.
  bool _isDismissAction(NamedArgument node) {
    final call = node.parent?.parent;
    if (call == null) return false;
    return RegExp(
      r'\b(cancel|close|dismiss)',
      caseSensitive: false,
    ).hasMatch(call.toSource());
  }

  bool _isUnexplainedEmpty(Block block) {
    // Check for any comments between `{` and `}`. An explanatory comment
    // (other than TODO/FIXME) indicates an intentional no-op.
    final start = block.leftBracket.end;
    final end = block.rightBracket.offset;
    if (start >= end || end > source.length) return true;
    final inside = source.substring(start, end).trim();
    if (inside.isEmpty) return true;
    return RegExp(r'\b(TODO|FIXME)\b', caseSensitive: false).hasMatch(inside);
  }

  String? _enclosingCallName(NamedArgument node) {
    final parent = node.parent;
    if (parent is! ArgumentList) return null;
    final call = parent.parent;
    if (call is InstanceCreationExpression) {
      return baseTypeName(call.constructorName.type.toSource());
    }
    if (call is MethodInvocation) {
      return call.methodName.name;
    }
    return null;
  }
}
