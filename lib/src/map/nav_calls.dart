/// Every place that moves the user to another screen: Navigator, go_router,
/// auto_route, Fluro, GetX, Beamer, Routemaster, Qlevar, `pages:` lists, and
/// the project's own helpers.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../types/analysis.dart';
import 'adapter_match.dart';
import 'lifting.dart';
import 'page_openers.dart';
import 'routes/navigator_pages.dart';
import 'routes/package_navigation.dart';
import 'routes/route_table.dart';
import 'screen_like.dart';

/// One navigation at one place in the code.
class NavSite {
  NavSite({
    required this.at,
    required this.targets,
    required this.how,
    this.argument,
    this.expression = '',
    this.tab = false,
    this.condition,
    this.via,
  });

  /// The handler that navigates for the call at [at].
  final String? via;

  /// The test under which a start screen is shown.
  final String? condition;

  final AstNode at;

  /// Screens it opens; empty when they cannot be known.
  final Set<ClassInfo> targets;
  final String how;
  final String? argument;

  /// Source text, shown for unresolved navigation.
  final String expression;

  /// Whether the targets are tabs of a shell.
  final bool tab;
}

/// The navigation of a project and the helpers it goes through.
class NavCalls {
  final List<NavSite> sites = [];
  final Set<String> helpers = {};

  /// Pages a shell switches between without navigating.
  final Set<ClassInfo> tabs = {};

  /// Pop-ups the project's own navigator shows.
  final List<Popup> popups = [];

  /// Functions whose navigation is told by the places that use them.
  final Set<AstNode> followed = {};

  /// A top-level function that navigates, to the places that use it.
  final Map<AstNode, List<AstNode>> helperUses = {};
}

const Set<String> _verbs = {
  'push', 'pushReplacement', 'pushAndRemoveUntil', 'popAndPush', //
  'restorablePush', 'restorablePushReplacement',
  'restorablePushAndRemoveUntil',
  'pushNamed', 'pushReplacementNamed', 'popAndPushNamed',
  'pushNamedAndRemoveUntil', 'restorablePushNamed',
  'restorablePushReplacementNamed', 'restorablePopAndPushNamed',
  'go', 'goNamed', 'replace', 'replaceNamed',
  'navigate', 'navigateNamed', 'navigateTo', 'pushPath', 'replacePath',
  'pushAll', 'replaceAll', 'popAndPushAll', 'pushAndPopUntil',
  'pushRoute', 'replaceRoute', 'navigateToPath',
};

const Set<String> _getVerbs = {
  'to', 'off', 'offAll', 'offUntil', //
  'toNamed', 'offNamed', 'offAllNamed', 'offAndToNamed', 'offNamedUntil',
};

const Set<String> _navigationTypes = {
  'Navigator', 'NavigatorState', 'BuildContext', 'GoRouter', //
  'StackRouter', 'TabsRouter', 'RootStackRouter', 'RoutingController',
  'FluroRouter', 'AppRouter',
};

final RegExp _navigationName = RegExp(
  r'(context|[Rr]outer|[Nn]avigator|currentState!?\??)(\(\w*\))?$|'
  r'^(Navigator|GoRouter|AutoRouter)\b',
);

const Set<String> _nameVerbs = {
  'toName', 'replaceAllWithName', 'replaceLastName', 'popUntilOrPushName', //
  'go', 'goNamed', 'navigateTo', 'navigateNamed', 'pushPath', 'replacePath', //
  'navigateToPath',
};

final RegExp _goingName = RegExp(r'^(show|push|open|go|navigate)($|[A-Z])');
final RegExp _helperName = RegExp(r'^(show|push|open|go|navigate)[A-Z]');

typedef _Value = ({Set<ClassInfo> screens, Set<AstNode> needs, bool fixed});

/// Finds all navigation in the project.
NavCalls findNavigation(
  Analysis analysis,
  RouteTable table, [
  AdapterMatcher? adapters,
]) {
  final matcher = adapters ?? AdapterMatcher(analysis);
  // What an adapted helper does inside is told by its callers.
  bool adaptedBody(NavSite site) => matcher.inNavigationHelper(site.at);
  final result = NavCalls();
  for (final call in analysis.calls.calls) {
    if (call.constructed != null) {
      _declarative(analysis, table, call, result);
      continue;
    }
    // Before `_destination`, which leaves project helpers to their bodies.
    final adapter = matcher.navigation(call);
    if (adapter != null) {
      _adapted(analysis, table, call, adapter, matcher, result);
      continue;
    }
    final routed = packageNavigation(analysis, call);
    if (routed != null) {
      final to = routed.destination;
      if (to == null) {
        result.sites.add(_unreadSite(call, call.name));
      } else {
        _navigate(analysis, table, call, to, result, matcher);
      }
      continue;
    }
    final popup = _popup(analysis, call);
    if (popup != null) {
      result.popups.add(popup);
      continue;
    }
    final destination = _destination(analysis, table, call);
    if (destination != null) {
      _navigate(analysis, table, call, destination, result, matcher);
    }
  }
  result.sites.removeWhere(adaptedBody);
  _selfOpenings(analysis, table, result);
  _presenterCalls(analysis, table, result);
  // Before and after, so that the callers of a pop-up are not followed.
  _dropPopups(analysis, result);
  _helperCalls(analysis, result);
  _dropPopups(analysis, result);
  _shellTabs(analysis, table, result);
  _reportWhereBuilt(analysis, result);
  _throughEvents(analysis, result);
  _throughMiddleware(analysis, result);
  _pathConstants(analysis, table, result);
  _unreadRouters(analysis, result);
  result.sites.removeWhere(adaptedBody);
  _helperUses(analysis, result);
  return result;
}

/// A call of a configured navigation helper.
void _adapted(
  Analysis analysis,
  RouteTable table,
  Call call,
  NavAdapter adapter,
  AdapterMatcher matcher,
  NavCalls result,
) {
  if (matcher.inNavigationHelper(call.node)) return;
  final destination = matcher.argument(call, adapter.target);
  if (destination == null) {
    result.sites.add(_unreadSite(call, adapter.routeKind));
    return;
  }
  _navigate(
    analysis,
    table,
    call,
    destination,
    result,
    matcher,
    how: adapter.routeKind,
  );
}

/// A navigation whose destination cannot be read.
NavSite _unreadSite(Call call, String how) {
  final source = call.node.toSource();
  return NavSite(
    at: call.node,
    targets: const {},
    how: how,
    expression: source.length > 80 ? source.substring(0, 80) : source,
  );
}

final RegExp _presents = RegExp(
  r'\b(showModalBottomSheet|showBottomSheet|showCupertinoModalPopup|'
  r'showCupertinoSheet|showCupertinoDialog|showGeneralDialog|showDialog)\b|'
  r'\.push\w*(<[\w<>?, ]*>)?\(',
);
final RegExp _widgetType = RegExp(r'\bWidget(Builder)?\b');

/// Calls that hand a whole page to a project function which shows it, such as a
/// sheet with a navigator of its own.
void _presenterCalls(Analysis analysis, RouteTable table, NavCalls result) {
  final project = analysis.project;
  final known = {for (final site in result.sites) site.at};
  for (final call in analysis.calls.calls) {
    if (call.constructed != null || known.contains(call.node)) continue;
    if (!_goingName.hasMatch(call.name)) continue;
    for (final function in analysis.calls.targets(call)) {
      final body = function.body;
      if (body == null || !_presents.hasMatch(body.toSource())) continue;
      final env = const Env().bind(function.node, call);
      final screens = <ClassInfo>{};
      for (final parameter
          in function.parameters?.parameters ?? <FormalParameter>[]) {
        if (!_widgetType.hasMatch(parameter.toSource())) continue;
        final value = env.argument(parameter, function.node).argument;
        if (value == null) continue;
        screens.addAll(
          table.finder.find(value).screens.where((c) => isPageLike(project, c)),
        );
      }
      if (screens.isEmpty) continue;
      result.sites.add(
        NavSite(at: call.node, targets: screens, how: function.name),
      );
    }
  }
}

/// Bars that switch between an application's main sections.
/// `CupertinoNavigationBar` is a title bar, not one of them.
final RegExp _appBarOfTabs = RegExp(
  r'\b(?!Cupertino(Sliver)?NavigationBar\b)'
  r'\w*(NavigationBar|NavigationRail|NavBar|BottomBar|CupertinoTabBar)\w*'
  r'(\.\w+)?(<\w+>)?\(',
);
final RegExp _tabStrip = RegExp(r'\bTabBar(\.\w+)?\(');

/// The pages of a `PageView`, `IndexedStack` or `TabBarView` in a widget that
/// also draws the application's navigation bar are its tabs. A `TabBar` alone
/// makes app tabs only on the screen the application starts with; elsewhere it
/// divides one page.
void _shellTabs(Analysis analysis, RouteTable table, NavCalls result) {
  final project = analysis.project;
  final starts = {
    for (final start in table.starts)
      for (final screen in start.screens) screen.name,
  };
  for (final call in analysis.calls.calls) {
    final shell = call.constructed;
    if (shell != 'PageView' &&
        shell != 'IndexedStack' &&
        shell != 'TabBarView') {
      continue;
    }
    final children = call.named('children');
    final cls = project.enclosingClass(call.node);
    if (children == null || cls == null) continue;
    final source = cls.node.toSource();
    final widget = project.isA(cls.name, 'State')
        ? cls.superclass?.args.firstOrNull?.name
        : cls.name;
    if (!_appBarOfTabs.hasMatch(source) &&
        !(starts.contains(widget) && _tabStrip.hasMatch(source))) {
      continue;
    }
    result.tabs.addAll(
      table.finder.find(children).screens.where((c) => isPageLike(project, c)),
    );
  }
}

final RegExp _popupName = RegExp(r'Popup|Toast|SnackBar|Sheet|(Dialog|Menu)$');

/// A helper that pops up a sheet, menu or message is not going anywhere, unless what
/// it shows is a whole page.
void _dropPopups(Analysis analysis, NavCalls result) {
  result.sites.removeWhere(
    (site) =>
        _popupName.hasMatch(site.how) &&
        site.targets.isNotEmpty &&
        !site.targets.any((c) => isPageLike(analysis.project, c)),
  );
}

const int _maxHelperDepth = 4;

/// A helper shared between screens: named for going somewhere, and static or
/// in a mixin or an extension. A call to one that navigates is
/// itself a navigation.
bool _isShared(FunctionInfo function) {
  if (!_goingName.hasMatch(function.name)) return false;
  final owner = function.owner;
  if (owner == null) return false;
  return function.isStatic ||
      function.extensionOn != null ||
      owner.node is MixinDeclaration;
}

/// Adds the places that call, or tear off, a shared helper with a fixed
/// destination.
void _helperCalls(Analysis analysis, NavCalls result) {
  var found = List<NavSite>.of(result.sites);
  final seen = <AstNode>{};
  for (var depth = 0; depth < _maxHelperDepth && found.isNotEmpty; depth++) {
    final next = <NavSite>[];
    for (final site in found) {
      final function = analysis.project.enclosingFunction(site.at);
      if (site.targets.isEmpty ||
          function == null ||
          !_isShared(function) ||
          !seen.add(function.node)) {
        continue;
      }
      for (final at in _uses(analysis, function)) {
        if (analysis.project.enclosingFunction(at)?.node == function.node) {
          continue;
        }
        next.add(
          NavSite(
            at: at,
            targets: site.targets,
            how: function.name,
            argument: site.argument,
            expression: function.name,
          ),
        );
      }
    }
    result.sites.addAll(next);
    found = next;
  }
}

/// How many pages a function may open and still say where each caller goes.
/// One with more chooses between them, and is listed as a hub.
const int _maxHelperPages = 2;

/// Fills in the callers of each top-level function that navigates: the link is
/// written once, in the function, and those places are what opens the page.
void _helperUses(Analysis analysis, NavCalls result) {
  final project = analysis.project;
  final opened = <FunctionInfo, Set<ClassInfo>>{};
  for (final site in result.sites) {
    final function = project.enclosingFunction(site.at);
    if (function == null || function.owner != null) continue;
    (opened[function] ??= {}).addAll(site.targets);
  }
  for (final MapEntry(key: function, value: pages) in opened.entries) {
    if (pages.isEmpty || pages.length > _maxHelperPages) continue;
    result.helperUses[function.node] = [
      for (final call in analysis.calls.callersOf(function.node))
        if (project.enclosingFunction(call.node)?.node != function.node)
          call.node,
    ];
  }
}

Iterable<AstNode> _uses(Analysis analysis, FunctionInfo function) sync* {
  for (final call in analysis.calls.callersOf(function.node)) {
    yield call.node;
  }
  final extended = function.extensionOn;
  if (extended == null || function.isGetter) return;
  // `onTap: context.openSettings`.
  for (final read in analysis.memberReads({function.name})) {
    final type = analysis.resolver.typeOf(read.target)?.name;
    if (analysis.project.isA(type, extended)) yield read.node;
  }
}

/// Pages that open themselves: `DetailPage().open()`, where `open` hands
/// `this` to a navigator.
void _selfOpenings(Analysis analysis, RouteTable table, NavCalls result) {
  for (final call in analysis.calls.calls) {
    if (call.constructed != null || !_goingVerb.hasMatch(call.name)) continue;
    if (!_isNavigator(analysis, call.target)) continue;
    final opener = selfOpener(analysis, call);
    if (opener == null) continue;
    final uses = _uses(analysis, opener.function).toList();
    for (final use in uses) {
      final receiver = receiverOf(use);
      if (receiver == null) continue;
      final source = use.toSource();
      result.sites.add(
        NavSite(
          at: use,
          targets: pagesOf(analysis, table.finder, receiver),
          how: opener.how,
          expression: source.length > 80 ? source.substring(0, 80) : source,
        ),
      );
    }
    if (uses.isEmpty) continue;
    result.followed.add(opener.function.node);
    result.sites.removeWhere((site) => identical(site.at, call.node));
  }
}

/// A pop-up shown by calling a navigator, such as `router.openDialog(..)`.
/// Methods called `show…` are read with the other dialogs already.
Popup? _popup(Analysis analysis, Call call) {
  if (call.name.startsWith('show')) return null;
  final kind = popupKind(call.name);
  if (kind == null || !_isNavigator(analysis, call.target)) return null;
  return (kind: kind, name: call.name, at: call.node);
}

/// Whether [target] is a navigator, a context, or the project's own router.
bool _isNavigator(Analysis analysis, Expression? target) {
  if (target == null) return false;
  final type = analysis.resolver.typeOf(target)?.name;
  if (type != null && _navigationTypes.contains(type)) return true;
  if (analysis.project.classNamed(type) != null) {
    return _routerName.hasMatch(type!);
  }
  return _navigationName.hasMatch(target.toSource()) ||
      _namesNavigator(analysis, target);
}

/// Whether [target] is a local holding a navigator:
/// `final nav = _key.currentState;`.
bool _namesNavigator(Analysis analysis, Expression target) {
  if (target is! SimpleIdentifier) return false;
  final declaration = analysis.resolver.lookup(target.name, target);
  return declaration is LocalDeclaration &&
      declaration.values.any((v) => _navigationName.hasMatch(v.toSource()));
}

/// `pushRootImmediately` and other ways a routing package spells `push`.
final RegExp _pushVariant = RegExp(r'^push[A-Z]\w*$');

/// Where a [_pushVariant] goes. The name alone proves nothing (a painting
/// context has `pushOpacity`), so it counts only when a page can be read.
Expression? _variantDestination(
  Analysis analysis,
  RouteTable table,
  Call call,
) {
  if (!_pushVariant.hasMatch(call.name)) return null;
  if (!_isNavigator(analysis, call.target)) return null;
  if (analysis.calls.targets(call).isNotEmpty) return null;
  final shown = call.named('builder') ?? call.named('page') ?? call.at(0);
  if (shown == null || table.finder.find(shown).screens.isEmpty) return null;
  return shown;
}

/// The argument of [call] that says where to go, when [call] is navigation.
Expression? _destination(Analysis analysis, RouteTable table, Call call) {
  final name = call.name;
  final target = call.target;
  final targetName = target?.toSource();
  if (targetName == 'Get') {
    return _getVerbs.contains(name) ? call.at(0) : null;
  }
  if (!_verbs.contains(name)) {
    return _variantDestination(analysis, table, call);
  }
  if (!_isNavigator(analysis, target)) {
    final kept = routeObject(analysis, table.finder, call);
    if (kept != null) return kept;
  }

  // A typed route navigates itself: `const HomeRoute().go(context)`.
  if (target != null) {
    final type = analysis.resolver.typeOf(target)?.name;
    final typed =
        table.finder.routeClasses.containsKey(type) &&
        analysis.project.isA(type, 'GoRouteData');
    if (typed || analysis.project.isA(type, 'GoRouteData')) return target;
  }
  // The project's own helper: the navigation inside it is followed instead.
  if (analysis.calls.targets(call).isNotEmpty) return null;

  if (targetName == 'Navigator') return call.at(1);
  if (name == 'navigateTo') {
    return call.positional.length > 1 ? call.at(1) : null;
  }
  if (target != null) {
    final type = analysis.resolver.typeOf(target)?.name;
    final known =
        type != null &&
        (_navigationTypes.contains(type) ||
            analysis.project.isA(type, 'RootStackRouter'));
    if (!known &&
        !_navigationName.hasMatch(targetName!) &&
        !_namesNavigator(analysis, target)) {
      return null;
    }
    if (type == 'String' || type == 'List' || type == 'Uri') return null;
  } else {
    // Unqualified calls are navigation only inside a navigator or context.
    final cls = analysis.project.enclosingClass(call.node);
    final node = cls?.node;
    final on = node is ExtensionDeclaration
        ? TypeRef.of(node.onClause?.extendedType)?.name
        : null;
    final inside =
        on == 'BuildContext' ||
        on == 'NavigatorState' ||
        analysis.project.isA(cls?.name, 'NavigatorState');
    final cascade = call.node.parent is CascadeExpression;
    if (!inside && !cascade) return null;
  }
  if (name == 'goNamed') return call.at(0) ?? call.named('name');
  final first = call.at(0);
  if (first == null) {
    return call.named('location') ?? call.named('route');
  }
  if (call.positional.length > 1 &&
      analysis.resolver.typeOf(first)?.name == 'BuildContext') {
    return call.at(1);
  }
  return first;
}

_Value _evaluate(
  Analysis analysis,
  RouteTable table,
  Call call,
  Expression destination,
  Env env,
) {
  final found = table.finder.find(destination, env);
  if (found.screens.isNotEmpty) {
    return (screens: found.screens, needs: found.needs, fixed: true);
  }
  final screens = <ClassInfo>{};
  final needs = {...found.needs};
  var fixed = false;
  final type = analysis.resolver.typeOf(destination)?.name;
  final textual = type == null || type == 'String' || type == 'Uri';
  if (textual || _nameVerbs.contains(call.name)) {
    for (final value in analysis.evaluator.texts(destination, env)) {
      needs.addAll(value.needs);
      fixed = fixed || value.significant;
      screens.addAll(table.resolve(value));
    }
  }
  return (screens: screens, needs: needs, fixed: fixed);
}

void _navigate(
  Analysis analysis,
  RouteTable table,
  Call call,
  Expression destination,
  NavCalls result,
  AdapterMatcher matcher, {
  String? how,
}) {
  final project = analysis.project;
  bool inWidget(AstNode at) {
    final cls = project.enclosingClass(at);
    return cls != null &&
        (project.isWidget(cls) || project.isA(cls.name, 'State'));
  }

  final lifted = follow<_Value>(
    analysis,
    call.node,
    evaluate: (env) => _evaluate(analysis, table, call, destination, env),
    needs: (v) => v.needs,
    // A widget's own navigation stays where it is as soon as the route is
    // readable; a helper's belongs to whoever chose its arguments.
    concrete: (v) =>
        v.screens.isNotEmpty &&
        (v.needs.isEmpty || v.fixed && inWidget(destination)),
    preferCallers: true,
    opaque: matcher.inNavigationHelper,
  );
  for (final use in lifted) {
    final direct = identical(use.site, call.node);
    final site = analysis.calls.callAt(use.site);
    if (!direct) {
      final helper = project.enclosingFunction(call.node)?.name;
      if (helper != null && _helperName.hasMatch(helper)) {
        result.helpers.add(helper);
      }
    }
    final arguments =
        site?.arguments.arguments
            .map((a) => a.toSource())
            .join(direct ? ' ' : ', ') ??
        '';
    final label = direct ? arguments : '${site?.label}($arguments)';
    result.sites.add(
      NavSite(
        at: use.site,
        targets: use.value.screens,
        how: direct ? how ?? call.name : site?.label ?? call.name,
        argument:
            call.named('arguments')?.toSource() ??
            call.named('extra')?.toSource(),
        expression: label.length > 80 ? label.substring(0, 80) : label,
      ),
    );
  }
  // Followed to callers that all say nothing: list the call itself as well.
  if (lifted.every(
    (use) => use.value.screens.isEmpty && !identical(use.site, call.node),
  )) {
    result.sites.add(_unreadSite(call, how ?? call.name));
  }
}

/// One route built into a local and pushed on several branches is one
/// navigation, written where it is built.
void _reportWhereBuilt(Analysis analysis, NavCalls result) {
  for (var i = 0; i < result.sites.length; i++) {
    final site = result.sites[i];
    final call = site.at is Expression
        ? analysis.calls.callAt(site.at as Expression)
        : null;
    for (final argument in call?.arguments.arguments ?? <Argument>[]) {
      final value = argument.argumentExpression;
      if (value is! SimpleIdentifier) continue;
      final declaration = analysis.resolver.lookup(value.name, value);
      if (declaration is! LocalDeclaration || declaration.values.length != 1) {
        continue;
      }
      final body = value.thisOrAncestorOfType<FunctionBody>();
      final uses = RegExp(
        'push\\w*(<[^>]*>)?\\(\\s*${value.name}\\b',
      ).allMatches(body?.toSource() ?? '');
      if (uses.length < 2) continue;
      result.sites[i] = NavSite(
        at: declaration.values.single,
        targets: site.targets,
        how: site.how,
        argument: site.argument,
        expression: site.expression,
      );
    }
  }
}

/// Navigation a bloc runs for an event is also asked for where the event is
/// added.
void _throughEvents(Analysis analysis, NavCalls result) {
  final sites = <NavSite>[];
  for (final site in result.sites) {
    final bloc = analysis.project.enclosingClass(site.at);
    final event = bloc != null && analysis.project.isA(bloc.name, 'Bloc')
        ? _eventAt(site.at, bloc)
        : null;
    final adds = [
      if (event != null)
        for (final call in analysis.calls.named('add'))
          if (_adds(analysis, call, bloc!, event) &&
              analysis.project.enclosingClass(call.node) != bloc)
            call,
    ];
    // The bloc's own line stays: it is where the screen changes.
    sites.add(site);
    for (final add in adds) {
      sites.add(
        NavSite(
          at: add.node,
          targets: site.targets,
          how: 'add $event',
          argument: site.argument,
          expression: 'add($event)',
        ),
      );
    }
  }
  result.sites
    ..clear()
    ..addAll(sites);
}

/// The event whose handling [at] is part of: under `if (event is E)`, in
/// `case E():`, or in what `on<E>` registers.
String? _eventAt(AstNode at, ClassInfo bloc) {
  String? method;
  for (AstNode? node = at; node != null; node = node.parent) {
    final parent = node.parent;
    if (parent is IfStatement && parent.thenStatement == node) {
      final test = parent.expression;
      if (test is IsExpression && test.notOperator == null) {
        return TypeRef.of(test.type)?.name;
      }
    }
    if (node is SwitchPatternCase) {
      final pattern = node.guardedPattern.pattern;
      if (pattern is ObjectPattern) return pattern.type.name.lexeme;
    }
    if (node is MethodDeclaration) method = node.name.lexeme;
    if (node is MethodInvocation && node.methodName.name == 'on') {
      return node.typeArguments?.arguments.firstOrNull?.toSource();
    }
  }
  if (method == null) return null;
  return RegExp(
    '\\bon<(\\w+)>\\(\\s*$method\\b',
  ).firstMatch(bloc.node.toSource())?[1];
}

/// Whether [call] is `bloc.add(Event(..))` for this event.
bool _adds(Analysis analysis, Call call, ClassInfo bloc, String event) {
  final argument = call.at(0);
  final target = call.target;
  if (argument == null || target == null) return false;
  final made = analysis.calls.callAt(argument);
  final name = made == null
      ? null
      : made.constructed ?? made.target?.toSource();
  return name == event && analysis.resolver.typeOf(target)?.name == bloc.name;
}

/// A redux middleware bound to an action type navigates for whoever
/// dispatches that action.
void _throughMiddleware(Analysis analysis, NavCalls result) {
  // Handler name to the action it is registered for.
  final handled = <String, String>{};
  for (final call in analysis.calls.calls) {
    if (call.constructed != 'TypedMiddleware') continue;
    final types = call.typeArguments?.arguments;
    final handler = call.at(0);
    if (types == null || types.length != 2 || handler == null) continue;
    final made = analysis.calls.callAt(handler);
    final name = made?.name ?? handler.toSource().split('.').last;
    handled[name] = types[1].toSource();
  }
  if (handled.isEmpty) return;
  final sites = <NavSite>[];
  for (final site in result.sites) {
    final handler = analysis.project.enclosingFunction(site.at)?.name;
    final action = handled[handler];
    final dispatches = [
      if (action != null)
        for (final call in analysis.calls.named('dispatch'))
          if (_constructs(analysis, call.at(0), action)) call,
    ];
    // An unknown target is listed where the navigation is written too.
    if (dispatches.isEmpty || site.targets.isEmpty) sites.add(site);
    for (final dispatch in dispatches) {
      sites.add(
        NavSite(
          at: dispatch.node,
          targets: site.targets,
          how: 'dispatch $action',
          argument: site.argument,
          expression: 'dispatch($action)',
          via: handler,
        ),
      );
    }
  }
  result.sites
    ..clear()
    ..addAll(sites);
}

bool _constructs(Analysis analysis, Expression? e, String type) {
  final made = e == null ? null : analysis.calls.callAt(e);
  return made != null &&
      (made.constructed ?? made.target?.toSource() ?? made.name) == type;
}

/// `router.goto(AppRoutes.settings)`: putting a constant a router delegate
/// knows on its stack goes to that constant's page.
void _pathConstants(Analysis analysis, RouteTable table, NavCalls result) {
  final pages = <String, Set<ClassInfo>>{};
  for (final entry in table.entries) {
    if (entry.system != navigatorPages) continue;
    (pages[entry.name!] ??= {}).addAll(entry.screens);
  }
  if (pages.isEmpty) return;
  for (final call in analysis.calls.calls) {
    final screens = {
      for (final argument in call.arguments.arguments)
        ...?_pagesFor(pages, argument.argumentExpression),
    };
    if (screens.isEmpty) continue;
    final keeper = analysis.calls.targets(call).any((target) {
      final owner = target.owner?.name;
      return analysis.project.isA(owner, 'RouterDelegate') ||
          analysis.project.isA(owner, 'ChangeNotifier') ||
          owner != null && _routerName.hasMatch(owner);
    });
    if (keeper) {
      result.sites.add(
        NavSite(at: call.node, targets: screens, how: call.name),
      );
    }
  }
}

/// The pages of the constant [e] names, also through a method on it such as
/// `Routes.artist.withArguments(..)`.
Set<ClassInfo>? _pagesFor(Map<String, Set<ClassInfo>> pages, Expression e) =>
    pages[e.toSource()] ??
    (e is MethodInvocation && e.realTarget != null
        ? _pagesFor(pages, e.realTarget!)
        : null);

final RegExp _routerName = RegExp(
  r'(Router|Navigator|Navigation\w*|Coordinator)(\.instance|\.I)?(\(\))?!?$',
  caseSensitive: false,
);
final RegExp _goingVerb = RegExp(
  r'^(go|goto|push|open|navigate|show|launch|start)($|[A-Z])|^to[A-Z]',
);

/// A call that asks a project router to go somewhere, of which nothing could
/// be read, is listed as unresolved rather than forgotten.
void _unreadRouters(Analysis analysis, NavCalls result) {
  final project = analysis.project;
  final read = {for (final site in result.sites) site.at};
  final navigating = {
    for (final site in result.sites) ?project.enclosingFunction(site.at)?.node,
  };
  for (final call in analysis.calls.calls) {
    final target = call.target;
    if (target == null || read.contains(call.node)) continue;
    if (!_goingVerb.hasMatch(call.name)) continue;
    final type = analysis.resolver.typeOf(target)?.name;
    // A package's own navigator is read where its calls are.
    if (project.classNamed(type) == null) continue;
    if (!_routerName.hasMatch(type!)) continue;
    final targets = analysis.calls.targets(call);
    if (targets.any((t) => navigating.contains(t.node))) continue;
    // A pop-up is listed with the dialogs, a page opening itself where used.
    if (popupKind(call.name) != null) continue;
    if (result.followed.contains(project.enclosingFunction(call.node)?.node)) {
      continue;
    }
    final source = call.node.toSource();
    result.sites.add(
      NavSite(
        at: call.node,
        targets: const {},
        how: call.name,
        expression: source.length > 80 ? source.substring(0, 80) : source,
      ),
    );
  }
}

/// Screens shown by constructing a widget: `Navigator(pages:)` and tab views.
void _declarative(
  Analysis analysis,
  RouteTable table,
  Call call,
  NavCalls result,
) {
  void show(Expression e, String how, {bool tab = false}) {
    final screens = table.finder.find(e).screens;
    if (screens.isEmpty) return;
    result.sites.add(NavSite(at: e, targets: screens, how: how, tab: tab));
  }

  void elements(CollectionElement element, String how, {bool tab = false}) {
    if (element is Expression) show(element, how, tab: tab);
    if (element is SpreadElement) {
      final inner = element.expression;
      if (inner is ListLiteral) {
        for (final e in inner.elements) {
          elements(e, how, tab: tab);
        }
      } else {
        show(inner, how, tab: tab);
      }
    }
    if (element is IfElement) {
      elements(element.thenElement, how, tab: tab);
      final other = element.elseElement;
      if (other != null) elements(other, how, tab: tab);
    }
    if (element is ForElement) elements(element.body, how, tab: tab);
  }

  switch (call.constructed) {
    case 'Navigator':
      final pages = call.named('pages');
      if (pages is ListLiteral) {
        for (final element in pages.elements) {
          elements(element, 'pages');
        }
      } else if (pages != null) {
        show(pages, 'pages');
      }
    case 'CupertinoTabView':
      final builder = call.named('builder');
      if (builder != null) show(builder, 'tab', tab: true);
    // A tab shell lists its pages: they are its tabs, not places it goes to.
    case 'AutoTabsRouter' || 'AutoTabsScaffold':
      final routes = call.named('routes');
      if (routes != null) {
        result.tabs.addAll(table.finder.find(routes).screens);
      }
  }
}
