/// auto_route: `@RoutePage` screens, the generated `XRoute` names and the
/// `AutoRoute` lists with their paths.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../../types/analysis.dart';
import 'route_table.dart';

/// Registers generated route classes and adds the declared routes.
void readAutoRoute(RouteTable table) {
  _registerPages(table);
  final analysis = table.analysis;
  final routes = [
    for (final call in analysis.calls.calls)
      if ((call.constructed?.endsWith('Route') ?? false) &&
          (call.named('page') != null || call.named('redirectTo') != null))
        call,
  ];
  final paths = <Call, String>{};

  String pathOf(Call call) => paths[call] ??= () {
    final parent = _parent(analysis, call);
    final own = call.named('path');
    final base = parent == null ? '' : pathOf(parent);
    if (own == null) return base;
    return RouteTable.join(base, analysis.evaluator.text(own).text);
  }();

  for (final call in routes) {
    final path = pathOf(call);
    final redirect = call.named('redirectTo');
    if (redirect != null) {
      final target = analysis.evaluator.text(redirect).text;
      final parent = _parent(analysis, call);
      table.startAt(
        call.node,
        Text.fixed(
          RouteTable.join(parent == null ? '' : pathOf(parent), target),
        ),
        'redirect',
      );
      continue;
    }
    final screens = _pageScreens(table, call.named('page')!);
    if (screens.isEmpty) continue;
    table.add(
      RouteEntry(
        screens: screens,
        system: 'auto_route',
        at: call.node,
        path: path.isEmpty ? null : path,
      ),
    );
    final initial = call.named('initial')?.toSource() == 'true';
    if (initial || path == '/' && _parent(analysis, call) == null) {
      table.hasInitialLocation = true;
      table.starts.add(AppStart(call.node, screens, 'initialRoute'));
    }
  }
}

/// The route whose `children:` contain [call].
Call? _parent(Analysis analysis, Call call) {
  for (var node = call.node.parent; node != null; node = node.parent) {
    if (node is! Expression) continue;
    final outer = analysis.calls.callAt(node);
    if (outer != null && outer.named('children') != null) return outer;
  }
  return null;
}

Set<ClassInfo> _pageScreens(RouteTable table, Expression page) {
  if (page is PrefixedIdentifier) {
    final generated = table.finder.routeClasses[page.prefix.name];
    if (generated != null) return generated;
  }
  if (page is SimpleIdentifier) {
    final cls = table.analysis.project.classNamed(page.name);
    if (cls != null) return {cls};
  }
  return const {};
}

void _registerPages(RouteTable table) {
  final project = table.analysis.project;
  var replace = 'Page|Screen,Route';
  for (final cls in project.allClasses) {
    final config =
        cls.annotation('AutoRouterConfig') ??
        cls.annotation('MaterialAutoRouter') ??
        cls.annotation('CupertinoAutoRouter') ??
        cls.annotation('AdaptiveAutoRouter');
    for (final a in config?.arguments?.arguments ?? <Argument>[]) {
      if (a is NamedArgument && a.name.lexeme == 'replaceInRouteName') {
        replace = table.analysis.evaluator.text(a.argumentExpression).text;
      }
    }
  }
  final parts = replace.split(',');
  final pattern = parts.length == 2 ? RegExp(parts[0]) : null;

  for (final cls in project.allClasses) {
    final annotation = cls.annotation('RoutePage');
    if (annotation == null) continue;
    String? name;
    for (final a in annotation.arguments?.arguments ?? <Argument>[]) {
      if (a is NamedArgument && a.name.lexeme == 'name') {
        name = table.analysis.evaluator.text(a.argumentExpression).text;
      }
    }
    if (name == null) {
      final renamed = pattern == null
          ? cls.name
          : cls.name.replaceFirst(pattern, parts[1]);
      name = renamed == cls.name ? '${cls.name}Route' : renamed;
    }
    (table.finder.routeClasses[name] ??= {}).add(cls);
  }
}
