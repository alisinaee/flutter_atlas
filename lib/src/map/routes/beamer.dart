/// Beamer: `RoutesLocationBuilder` maps, `BeamLocation.buildPages` and the
/// delegate's initial path.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../../types/analysis.dart';
import '../../types/literal_sources.dart';
import 'package_routes.dart';
import 'route_table.dart';

const String _package = 'beamer';
const String _system = 'beamer';

/// Adds Beamer routes.
void readBeamer(RouteTable table) {
  final calls = table.analysis.calls;
  for (final call in calls.constructionsOf('RoutesLocationBuilder')) {
    if (!usesPackage(table, call.node, _package)) continue;
    for (final entry in mapEntries(table, call.named('routes'))) {
      table.add(
        RouteEntry(
          screens: table.finder.find(entry.value).screens,
          system: _system,
          at: entry,
          path: readableText(table, entry.key),
        ),
      );
    }
  }
  for (final cls in table.analysis.project.allClasses) {
    if (!cls.isAbstract &&
        table.analysis.project.isA(cls.name, 'BeamLocation') &&
        cls.unit.importsPackage(_package)) {
      _readLocation(table, cls);
    }
  }
  for (final call in calls.constructionsOf('BeamerDelegate')) {
    if (!usesPackage(table, call.node, _package)) continue;
    final initial = call.named('initialPath');
    if (initial != null) {
      table.hasInitialLocation = true;
      table.startAt(
        initial,
        table.analysis.evaluator.text(initial),
        'initialPath',
      );
    }
    final missing = call.named('notFoundPage');
    if (missing != null) {
      table.add(
        RouteEntry(
          screens: table.finder.find(missing).screens,
          system: 'beamer not found',
          at: missing,
        ),
      );
    }
  }
}

/// One page of a location's stack, and the conditions it is under.
typedef _Page = ({Expression page, List<(Expression, bool)> when});

/// A path shows the last page of the stack whose conditions hold for it. When
/// that cannot be decided the path stays unknown.
void _readLocation(RouteTable table, ClassInfo cls) {
  final patterns = _patterns(table, cls);
  final pages = <_Page>[];
  for (final value in returnedExpressions(cls.methods['buildPages']?.body)) {
    if (value is ListLiteral) {
      for (final element in value.elements) {
        _collect(element, const [], pages);
      }
    } else {
      pages.add((page: value, when: const []));
    }
  }
  final shown = <Expression>{};
  for (final pattern in patterns) {
    final top = _top(pages, pattern);
    if (top == null) continue;
    final screens = table.finder.find(top).screens;
    if (screens.isEmpty) continue;
    shown.add(top);
    table.add(
      RouteEntry(screens: screens, system: _system, at: top, path: pattern),
    );
  }
  for (final page in pages) {
    if (shown.contains(page.page)) continue;
    table.add(
      RouteEntry(
        screens: table.finder.find(page.page).screens,
        system: _system,
        at: page.page,
      ),
    );
  }
}

List<String> _patterns(RouteTable table, ClassInfo cls) {
  final values = <Expression>[];
  for (final name in const ['pathPatterns', 'pathBlueprints']) {
    values.addAll(returnedExpressions(cls.methods[name]?.body));
    values.addAll([?cls.fields[name]?.initializer]);
  }
  final patterns = <String>[];
  for (final value in values) {
    followValues(table.analysis, value, (list) {
      if (list is! ListLiteral) return;
      for (final element in list.elements) {
        if (element is! Expression) continue;
        final text = readableText(table, element);
        if (text != null) patterns.add(text);
      }
    });
  }
  return patterns;
}

void _collect(
  CollectionElement element,
  List<(Expression, bool)> when,
  List<_Page> out,
) {
  if (element is Expression) out.add((page: element, when: when));
  if (element is SpreadElement) {
    final inner = element.expression;
    if (inner is ListLiteral) {
      for (final e in inner.elements) {
        _collect(e, when, out);
      }
    }
  }
  if (element is IfElement) {
    final test = element.expression;
    _collect(element.thenElement, [...when, (test, true)], out);
    final other = element.elseElement;
    if (other != null) _collect(other, [...when, (test, false)], out);
  }
}

Expression? _top(List<_Page> pages, String pattern) {
  final segments = pattern.split('/').where((s) => s.isNotEmpty).toSet();
  Expression? top;
  for (final page in pages) {
    var holds = true;
    var unknown = false;
    for (final (test, wanted) in page.when) {
      final value = _holds(test, segments);
      if (value == null) unknown = true;
      if (value != null && value != wanted) holds = false;
    }
    if (!holds) continue;
    // A page that may or may not lie on top makes the top unknown.
    top = unknown ? null : page.page;
  }
  return top;
}

final RegExp _hasParameter = RegExp(
  r'''\.pathParameters\.containsKey\(\s*['"](\w+)['"]\s*\)$''',
);
final RegExp _hasSegment = RegExp(
  r'''\.(?:pathSegments|pathPatternSegments|pathBlueprintSegments)'''
  r'''\.contains\(\s*['"]([\w\-]+)['"]\s*\)$''',
);

/// Whether [test] holds for a path with these [segments]; `null` when it asks
/// about something else.
bool? _holds(Expression test, Set<String> segments) {
  if (test is ParenthesizedExpression) return _holds(test.expression, segments);
  if (test is PrefixExpression && test.operator.lexeme == '!') {
    final value = _holds(test.operand, segments);
    return value == null ? null : !value;
  }
  if (test is BinaryExpression && test.operator.lexeme == '&&') {
    final left = _holds(test.leftOperand, segments);
    final right = _holds(test.rightOperand, segments);
    if (left == false || right == false) return false;
    return left == null || right == null ? null : true;
  }
  final source = test.toSource();
  final parameter = _hasParameter.firstMatch(source)?[1];
  if (parameter != null) return segments.contains(':$parameter');
  final segment = _hasSegment.firstMatch(source)?[1];
  return segment == null ? null : segments.contains(segment);
}
