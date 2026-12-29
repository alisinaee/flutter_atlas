import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../atlas.dart';
import 'context.dart';
import 'health.dart';

/// Reports Bloc/Cubit error states that are emitted by a UI-connected state
/// holder but never checked or rendered by any widget.
class ErrorStateNotShownRule extends Rule {
  const ErrorStateNotShownRule();

  @override
  String get id => 'error-state-not-shown';

  @override
  String get summary =>
      'A Bloc or Cubit emits an error state that no widget checks or displays to the user.';

  static final RegExp _errorStateName = RegExp(r'(Error|Fail|Failure)$');

  static const Set<String> _blocWidgets = {
    'BlocBuilder',
    'BlocListener',
    'BlocConsumer',
    'BlocSelector',
  };

  @override
  Iterable<Finding> run(RuleContext context) {
    final blocHolders = <String, Map<String, Object?>>{};
    for (final holder in context.logic) {
      final kind = asString(holder['k']) ?? '';
      final name = asString(holder['n']);
      if (name != null && (kind == 'Bloc' || kind == 'Cubit')) {
        blocHolders[name] = holder;
      }
    }
    if (blocHolders.isEmpty) return const [];

    // Find which Blocs/Cubits actually have UI observers and collect all
    // state-type mentions across IR and source files.
    final observedHolders = <String>{};
    final handledStates = <String>{};
    final holdersWithExhaustiveSwitch = <String>{};

    final rx = asMap(context.map['rx']);
    if (rx != null) {
      for (final entry in rx.entries) {
        if (asList(entry.value).isNotEmpty) {
          handledStates.add(entry.key);
        }
      }
    }

    for (final file in context.ir) {
      final filePath = asString(file['f']) ?? '';
      for (final cls in asMapList(file['classes'])) {
        final clsName = asString(cls['n']) ?? '';
        // Skip the Bloc/Cubit definition class itself when counting UI references.
        final isHolderClass = blocHolders.containsKey(clsName);

        for (final method in asMapList(cls['m'])) {
          for (final op in asMapList(method['ops'])) {
            final opName = asString(op['n']) ?? '';
            final ta = asString(op['ta']) ?? '';
            final target = asString(op['t']) ?? '';

            if (_blocWidgets.contains(opName) && ta.isNotEmpty) {
              final args = splitGenericArgs(ta);
              if (args.isNotEmpty) {
                final holderName = baseTypeName(args.first);
                if (holderName != null && blocHolders.containsKey(holderName)) {
                  observedHolders.add(holderName);
                }
              }
            } else if ((opName == 'watch' || opName == 'select') &&
                target.contains('context') &&
                ta.isNotEmpty) {
              final args = splitGenericArgs(ta);
              if (args.isNotEmpty) {
                final holderName = baseTypeName(args.first);
                if (holderName != null && blocHolders.containsKey(holderName)) {
                  observedHolders.add(holderName);
                }
              }
            }

            if (isHolderClass) continue;

            // Collect state class checks in `if`, `case`, `#is`.
            for (final field in ['if', 'case', 's']) {
              final text = asString(op[field]);
              if (text == null) continue;
              if (field == 's' && opName != '#is') continue;
              for (final m in RegExp(r'\b([A-Z]\w+)\b').allMatches(text)) {
                handledStates.add(m.group(1)!);
              }
            }

            // Freezed/union `.when(...)` / `.maybeWhen(...)` / `.map(...)`.
            if (opName == 'when' ||
                opName == 'maybeWhen' ||
                opName == 'map' ||
                opName == 'maybeMap') {
              final named = asMap(op['na']);
              if (named != null &&
                  (named.containsKey('error') ||
                      named.containsKey('failure') ||
                      named.containsKey('orElse'))) {
                // Conservative: mark holders referenced in this file.
                for (final h in blocHolders.keys) {
                  if (filePath == asString(blocHolders[h]!['f'])) continue;
                  holdersWithExhaustiveSwitch.add(h);
                }
              }
            }
          }
        }
      }
    }

    // Direct references in code, such as switch patterns, outside the classes
    // that declare or emit the states.
    final errorStates = {
      for (final h in blocHolders.values)
        for (final st in asStringList(h['states']))
          if (_errorStateName.hasMatch(st)) st,
    };
    final declaring = {
      ...blocHolders.keys,
      for (final h in blocHolders.values) ...asStringList(h['states']),
    };
    for (final file in context.ir) {
      final parsed = context.parseFile(asString(file['f']) ?? '');
      if (parsed == null) continue;
      parsed.unit.accept(
        _StateReferenceVisitor(errorStates, declaring, handledStates),
      );
    }

    // A widget that mentions errors may show them from a catch-all branch.
    final errorAware = _holdersWithErrorUi(context, blocHolders.keys.toSet());

    final findings = <Finding>[];
    for (final entry in blocHolders.entries) {
      final holderName = entry.key;
      final holder = entry.value;
      if (!observedHolders.contains(holderName)) continue;
      if (holdersWithExhaustiveSwitch.contains(holderName) ||
          errorAware.contains(holderName)) {
        continue;
      }

      final ext = asString(holder['x']) ?? '';
      final extArgs = splitGenericArgs(ext);
      final baseState = extArgs.isNotEmpty ? baseTypeName(extArgs.last) : null;

      final emittedStates = asStringList(holder['states']);
      final unhandledErrors = <String>[];
      for (final st in emittedStates) {
        if (!_errorStateName.hasMatch(st)) continue;
        if (st == baseState) continue;
        // Skip if this state or any superclass error type is handled.
        final isHandled =
            handledStates.contains(st) ||
            handledStates.any(
              (h) =>
                  h != baseState &&
                  _errorStateName.hasMatch(h) &&
                  context.isSubtypeOf(st, h),
            );
        if (!isHandled) {
          unhandledErrors.add(st);
        }
      }

      if (unhandledErrors.isEmpty) continue;

      final holderFile = asString(holder['f']);
      final holderLine = asInt(holder['l']) ?? 1;
      if (holderFile == null || holderFile.isEmpty) continue;

      final evidence = <Evidence>[Evidence(holderFile, holderLine)];
      for (final m in asMapList(holder['m'])) {
        final emits = asStringList(m['emit']);
        if (emits.any(unhandledErrors.contains)) {
          final ml = asInt(m['l']);
          if (ml != null && ml >= 1) {
            evidence.add(Evidence(holderFile, ml));
          }
        }
      }

      final stateList = unhandledErrors.join(', ');
      findings.add(
        Finding(
          rule: id,
          severity: Severity.risk,
          title: '$holderName emits $stateList without a UI handler',
          detail:
              'Widgets observe $holderName, but none check for $stateList, '
              'so failures may leave the user without feedback.',
          evidence: dedupeEvidence(evidence),
          fix:
              'Handle $stateList in a BlocListener or BlocBuilder for $holderName to show feedback.',
        ),
      );
    }
    return findings;
  }

  /// Holders with a Bloc widget whose code mentions an error or failure.
  Set<String> _holdersWithErrorUi(RuleContext context, Set<String> holders) {
    final found = <String>{};
    for (final file in context.ir) {
      final parsed = context.parseFile(asString(file['f']) ?? '');
      parsed?.unit.accept(_ErrorUiVisitor(holders, found));
    }
    return found;
  }
}

class _ErrorUiVisitor extends RecursiveAstVisitor<void> {
  _ErrorUiVisitor(this.holders, this.found);

  static final RegExp _errorWord = RegExp(r'error|fail', caseSensitive: false);

  /// Image and network placeholders, which say nothing about state errors.
  static final RegExp _unrelated = RegExp(r'\berror(Widget|Builder)\b');

  final Set<String> holders;
  final Set<String> found;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _check(node.constructorName.type.toSource(), node);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    // Without `const` or `new`, a constructor parses as a method call.
    final types = node.typeArguments?.toSource() ?? '';
    _check('${node.methodName.name}$types', node);
    super.visitMethodInvocation(node);
  }

  void _check(String type, Expression node) {
    final widget = baseTypeName(type);
    if (!ErrorStateNotShownRule._blocWidgets.contains(widget)) return;
    final args = splitGenericArgs(type);
    if (args.isEmpty) return;
    final holder = baseTypeName(args.first);
    if (holder == null || !holders.contains(holder)) return;
    final source = node
        .toSource()
        .replaceAll(type, '')
        .replaceAll(args.join(', '), '')
        .replaceAll(_unrelated, '');
    if (_errorWord.hasMatch(source)) found.add(holder);
  }
}

/// Records which of [wanted] are named outside the [declaring] classes.
class _StateReferenceVisitor extends RecursiveAstVisitor<void> {
  _StateReferenceVisitor(this.wanted, this.declaring, this.found);

  final Set<String> wanted;
  final Set<String> declaring;
  final Set<String> found;

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    if (declaring.contains(node.namePart.typeName.lexeme)) return;
    super.visitClassDeclaration(node);
  }

  @override
  void visitNamedType(NamedType node) {
    _record(node.name.lexeme);
    super.visitNamedType(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) => _record(node.name);

  void _record(String name) {
    if (wanted.contains(name)) found.add(name);
  }
}
