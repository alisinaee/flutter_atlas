/// Pure AST text and structural helpers for IR extraction.
library;

import 'package:analyzer/dart/ast/ast.dart';

final RegExp _whitespacePattern = RegExp(r'\s+');
final RegExp _interpolationWrapperPattern = RegExp(r'^\$\{?|\}$');
final RegExp _primaryParamPattern = RegExp(
  r'(?:final |var )?([\w<>?, .]+?) (\w+)(?: ?=.*)?$',
);

/// Collapses runs of whitespace in [text] to single spaces and truncates at [maxLength].
String truncateNormalized(String text, [int maxLength = 160]) {
  final normalized = text.replaceAll(_whitespacePattern, ' ');
  return normalized.length > maxLength
      ? '${normalized.substring(0, maxLength)}…'
      : normalized;
}

/// Extracts a readable string representation from a string literal AST [node].
///
/// Returns `null` when [node] is not a simple, adjacent, or interpolated string.
String? extractStringLiteral(AstNode? node) {
  if (node is SimpleStringLiteral) {
    return node.value;
  }
  if (node is AdjacentStrings) {
    return node.strings.map((part) => extractStringLiteral(part) ?? '').join();
  }
  if (node is StringInterpolation) {
    return node.elements.map((element) {
      if (element is InterpolationString) {
        return element.value;
      }
      final expr = element.toSource().replaceAll(
        _interpolationWrapperPattern,
        '',
      );
      return '{${truncateNormalized(expr, 60)}}';
    }).join();
  }
  return null;
}

/// Extracts field names and types from a Dart primary constructor declaration.
Map<String, String> extractPrimaryConstructorFields(ClassNamePart namePart) {
  final fields = <String, String>{};
  if (namePart is! PrimaryConstructorDeclaration) {
    return fields;
  }
  return extractFormalParameterFields(namePart.formalParameters);
}

/// Extracts `(name, type)` pairs from a formal parameter list (e.g. a
/// primary constructor or a `@freezed` redirecting factory constructor).
Map<String, String> extractFormalParameterFields(FormalParameterList params) {
  final fields = <String, String>{};
  for (final param in params.parameters) {
    final name = param.name?.lexeme;
    if (name == null || name.isEmpty) continue;
    final raw = param.toSource().replaceAll(_paramPrefixPattern, '').trim();
    // Strip trailing default value `= ...` outside generic angle brackets.
    final eqIdx = _topLevelEqualsIndex(raw);
    final withoutDefault = (eqIdx >= 0 ? raw.substring(0, eqIdx) : raw).trim();
    final match = _primaryParamPattern.firstMatch(withoutDefault);
    if (match != null) {
      fields[match[2]!] = match[1]!.replaceAll('final ', '').trim();
    } else if (param is RegularFormalParameter && param.type != null) {
      fields[name] = param.type!.toSource();
    }
  }
  return fields;
}

final RegExp _paramPrefixPattern = RegExp(
  r'^(?:@[\w.]+(?:\([^)]*\))?\s+)*(?:required\s+|covariant\s+)*',
);

int _topLevelEqualsIndex(String text) {
  var depth = 0;
  for (var i = 0; i < text.length; i++) {
    final c = text.codeUnitAt(i);
    if (c == 0x3c /* < */ || c == 0x28 /* ( */) {
      depth++;
    } else if (c == 0x3e /* > */ || c == 0x29 /* ) */) {
      if (depth > 0) depth--;
    } else if (c == 0x3d /* = */ && depth == 0) {
      return i;
    }
  }
  return -1;
}

/// Private classes that a single `class Name = _Body with ...;` in the same
/// file publishes, as body name to alias. The pair is one class, known by the
/// public name and written where the body is.
Map<String, ClassTypeAlias> publishedClasses(CompilationUnit unit) {
  final bodies = {
    for (final d in unit.declarations)
      if (d is ClassDeclaration) d.namePart.typeName.lexeme,
  };
  final aliases = <String, List<ClassTypeAlias>>{};
  for (final d in unit.declarations.whereType<ClassTypeAlias>()) {
    final body = d.superclass.name.lexeme;
    if (body.startsWith('_') && bodies.contains(body)) {
      (aliases[body] ??= []).add(d);
    }
  }
  return {
    for (final MapEntry(:key, :value) in aliases.entries)
      if (value.length == 1) key: value.single,
  };
}

/// Finds the nearest enclosing `if`-then condition or `switch` case above [node].
({String? ifCondition, String? switchCase}) findEnclosingBranch(AstNode node) {
  AstNode? current = node;
  while (current != null && current is! ClassDeclaration) {
    final parent = current.parent;
    if (parent is IfStatement && identical(parent.thenStatement, current)) {
      return (
        ifCondition: truncateNormalized(parent.expression.toSource(), 90),
        switchCase: null,
      );
    }
    if (parent is IfElement && identical(parent.thenElement, current)) {
      return (
        ifCondition: truncateNormalized(parent.expression.toSource(), 90),
        switchCase: null,
      );
    }
    if (parent is SwitchPatternCase) {
      return (
        ifCondition: null,
        switchCase: parent.guardedPattern.toSource(),
      );
    }
    if (parent is SwitchCase) {
      return (
        ifCondition: null,
        switchCase: parent.expression.toSource(),
      );
    }
    current = parent;
  }
  return (ifCondition: null, switchCase: null);
}
