/// Ways a project opens a page without naming a navigator at the call: a route
/// object kept beside the page, a page that opens itself, and pop-ups shown by
/// the project's own router.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../types/analysis.dart';
import 'routes/screen_finder.dart';

/// The route object [call] is made on, when it holds a page:
/// `DetailPage.route.go(context)` with
/// `static const route = AppRoute(page: DetailPage.new)`.
Expression? routeObject(Analysis analysis, ScreenFinder finder, Call call) {
  final target = call.target;
  if (target == null) return null;
  final initializer = _heldBy(analysis, target)?.initializer;
  if (initializer == null) return null;
  final constructed = analysis.calls.callAt(initializer)?.constructed;
  if (constructed == null) return null;
  final cls = analysis.project.classNamed(constructed);
  // A widget kept in a field is a page, not a way to open one.
  if (cls != null && analysis.project.isWidget(cls)) return null;
  return finder.find(target).screens.isEmpty ? null : target;
}

/// The static field or top-level variable [e] reads.
VariableInfo? _heldBy(Analysis analysis, Expression e) {
  final project = analysis.project;
  switch (e) {
    case SimpleIdentifier():
      final declaration = analysis.resolver.lookup(e.name, e);
      return declaration is FieldDeclarationRef ? declaration.variable : null;
    case PrefixedIdentifier(:final prefix, :final identifier)
        when project.classNamed(prefix.name) != null:
      return project.field(prefix.name, identifier.name);
    default:
      return null;
  }
}

/// A member that hands its own page to a navigator, such as
/// `extension on Page { open() => router.push(this); }`.
class SelfOpener {
  const SelfOpener(this.function, this.how);

  final FunctionInfo function;

  /// The member's name, shown as the way the page was opened.
  final String how;
}

/// The function around [call] when [call] passes `this` on, else `null`.
SelfOpener? selfOpener(Analysis analysis, Call call) {
  final passesItself = call.arguments.arguments.any(
    (a) => a.argumentExpression is ThisExpression,
  );
  if (!passesItself) return null;
  final function = analysis.project.enclosingFunction(call.node);
  if (function?.owner == null || function!.isStatic) return null;
  return SelfOpener(function, function.name);
}

/// The object a member is used on: `page` in `page.open()` or `page.open`.
Expression? receiverOf(AstNode use) => switch (use) {
  MethodInvocation(:final realTarget) => realTarget,
  PrefixedIdentifier(:final prefix) => prefix,
  PropertyAccess(:final realTarget) => realTarget,
  _ => null,
};

/// The pages [receiver] can be: what it constructs, otherwise its type.
Set<ClassInfo> pagesOf(
  Analysis analysis,
  ScreenFinder finder,
  Expression receiver,
) {
  final built = finder.find(receiver).screens;
  if (built.isNotEmpty) return built;
  final type = analysis.resolver.typeOf(receiver)?.name;
  final cls = analysis.project.classNamed(type);
  final isPage =
      cls != null &&
      analysis.project.isWidget(cls) &&
      analysis.project.subtypesOf(cls.name).isEmpty;
  return isPage ? {cls} : const {};
}

/// A pop-up shown through a navigator: `router.openDialog(..)`.
typedef Popup = ({String kind, String name, Expression at});

final RegExp _popupVerb = RegExp(
  r'^(show|push|open|navigate|present|display)(\w*)(Dialog|Sheet|Menu|Popup)$',
);

/// The kind of pop-up a navigator method called [name] shows, or `null` when
/// its name does not say that it shows one.
String? popupKind(String name) => switch (_popupVerb.firstMatch(name)?[3]) {
  'Sheet' => 'sheet',
  'Menu' => 'menu',
  'Dialog' || 'Popup' => 'dialog',
  _ => null,
};
