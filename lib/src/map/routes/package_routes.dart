/// Shared reading of the route declarations of routing packages.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../../types/literal_sources.dart';
import 'route_table.dart';

/// Whether the file of [at] imports `package:[package]`. Names alone never
/// make something a route.
bool usesPackage(RouteTable table, AstNode at, String package) =>
    table.analysis.project.unitOf(at).importsPackage(package);

/// The entries of the map that [e] stands for, spreads and branches included.
List<MapLiteralEntry> mapEntries(RouteTable table, Expression? e) {
  final found = <MapLiteralEntry>[];
  if (e == null) return found;
  void visitElement(CollectionElement element) {
    switch (element) {
      case MapLiteralEntry():
        found.add(element);
      case SpreadElement():
        found.addAll(mapEntries(table, element.expression));
      case IfElement():
        _branches(element).forEach(visitElement);
      default:
        break;
    }
  }

  followValues(table.analysis, e, (value) {
    if (value is SetOrMapLiteral) value.elements.forEach(visitElement);
  });
  return found;
}

/// The elements of the list that [e] stands for, spreads, branches and names
/// followed.
List<Expression> listValues(RouteTable table, Expression? e, [int depth = 0]) {
  final found = <Expression>[];
  if (e == null || depth > 8) return found;
  void visitElement(CollectionElement element) {
    switch (element) {
      case Expression():
        followValues(table.analysis, element, (value) {
          if (value is ListLiteral) {
            found.addAll(listValues(table, value, depth + 1));
          } else {
            found.add(value);
          }
        });
      case SpreadElement():
        found.addAll(listValues(table, element.expression, depth + 1));
      case IfElement():
        _branches(element).forEach(visitElement);
      case ForElement():
        visitElement(element.body);
      default:
        break;
    }
  }

  followValues(table.analysis, e, (value) {
    if (value is ListLiteral) value.elements.forEach(visitElement);
  });
  return found;
}

List<CollectionElement> _branches(IfElement element) => [
  element.thenElement,
  ?element.elseElement,
];

/// The text of [e], or `null` when it cannot be read.
String? readableText(RouteTable table, Expression? e) {
  if (e == null) return null;
  final value = table.analysis.evaluator.text(e);
  return value.isUnknown ? null : value.text;
}
