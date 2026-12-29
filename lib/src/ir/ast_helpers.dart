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
  for (final param in namePart.formalParameters.parameters) {
    final source = param.toSource().replaceAll('required ', '');
    final match = _primaryParamPattern.firstMatch(source);
    if (match != null) {
      fields[match[2]!] = match[1]!.replaceAll('final ', '').trim();
    }
  }
  return fields;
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
