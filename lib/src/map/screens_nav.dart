/// Screen discovery, widget-to-screen ownership propagation, and navigation
/// edge resolution.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../ir/ast_helpers.dart';
import '../types/analysis.dart';
import 'adapter_match.dart';
import 'actions.dart';
import 'hubs.dart';
import 'steps.dart';
import 'nav_calls.dart';
import 'page_openers.dart';
import 'routes/route_table.dart';
import 'state_holders.dart';
import 'symbol_index.dart';

/// Metadata for a discovered screen or tab.
class ScreenEntry {
  ScreenEntry({
    required this.id,
    required this.route,
    required this.kind,
    this.argumentType,
  });

  final String id;
  final String route;
  final String kind;
  String? argumentType;
}

/// A place that opens a page through a shared helper.
typedef NavUse = ({String file, int line, String cls});

/// A resolved navigation edge between two screens.
class NavEdge {
  const NavEdge({
    required this.fromScreen,
    required this.toScreen,
    required this.widget,
    required this.line,
    required this.file,
    required this.how,
    this.argument,
    this.label,
    this.callbackOn,
    this.condition,
    this.via,
    this.by = const [],
  });

  /// Where this screen calls the shared helper the link is written in.
  final List<NavUse> by;

  final String fromScreen;
  final String toScreen;
  final String widget;
  final int line;
  final String file;
  final String how;
  final String? argument;
  final String? label;
  final String? callbackOn;
  final String? condition;

  /// `Controller.method` when the navigation is inside a state holder.
  final String? via;
}

/// A navigation call whose destination could not be resolved statically.
class UnresolvedNav {
  const UnresolvedNav({
    required this.widget,
    required this.line,
    required this.file,
    required this.expression,
  });

  final String widget;
  final int line;
  final String file;
  final String expression;
}

/// A navigation call originating outside any screen widget targeting a known
/// screen.
class ExternalNav {
  const ExternalNav({
    required this.toScreen,
    required this.file,
    required this.line,
    this.condition,
    this.by = const [],
  });

  /// The callers of the shared helper the link is written in.
  final List<NavUse> by;

  final String toScreen;
  final String file;
  final int line;

  /// The test under which the application starts here.
  final String? condition;
}

/// A self-navigation call (a screen opening another instance of itself).
class SelfNav {
  const SelfNav({
    required this.screen,
    required this.file,
    required this.line,
    this.by = const [],
  });

  /// Where the screen calls the shared helper the link is written in.
  final List<NavUse> by;

  final String screen;
  final String file;
  final int line;
}

/// Combined navigation analysis result.
class NavigationAnalysis {
  const NavigationAnalysis({
    required this.screens,
    required this.screenWidgets,
    required this.widgetOwners,
    required this.pushHelpers,
    required this.edges,
    required this.unresolved,
    required this.externalNavs,
    required this.selfNavs,
    required this.routeTotalCount,
    required this.routeResolvedCount,
    this.steps = const {},
    this.screenHolders = const {},
    this.hubs = const [],
    this.popups = const [],
  });

  /// Pop-ups shown by the project's own navigator.
  final List<Popup> popups;

  /// Functions that choose between pages by a value.
  final List<Hub> hubs;

  /// The state holders whose methods act for a screen.
  final Map<String, Set<String>> screenHolders;

  /// Pages within a screen, by screen.
  final Map<String, ScreenSteps> steps;

  final Map<String, ScreenEntry> screens;
  final Map<String, Set<String>> screenWidgets;
  final Map<String, List<String>> widgetOwners;
  final Set<String> pushHelpers;
  final List<NavEdge> edges;
  final List<UnresolvedNav> unresolved;
  final List<ExternalNav> externalNavs;
  final List<SelfNav> selfNavs;
  final int routeTotalCount;
  final int routeResolvedCount;
}

/// Discovers screens, computes widget ownership and resolves navigation edges.
///
/// A screen is the target of a route or a navigation call, the application's
/// home, or a tab of a shell.
NavigationAnalysis analyzeNavigation({
  required SymbolIndex index,
  required Analysis analysis,
  required UserActions actions,
  AdapterMatcher? adapters,
}) {
  final table = RouteTable.build(analysis);
  final navigation = findNavigation(analysis, table, adapters);
  final screens = _discoverScreens(index, table, navigation);

  final down = <String, Set<String>>{};
  final owner = <String, List<String>>{};
  final wrapping = {
    for (final entry in table.finder.wrappers.entries)
      entry.key.id: [for (final cls in entry.value) cls.id],
  };
  for (final screenId in screens.keys) {
    final seen = <String>{screenId, ...?wrapping[screenId]};
    final queue = <String>[...seen];
    while (queue.isNotEmpty) {
      final current = queue.removeLast();
      for (final child in index.composition[current] ?? const <String>{}) {
        if (!seen.contains(child) && !screens.containsKey(child)) {
          seen.add(child);
          queue.add(child);
        }
      }
    }
    down[screenId] = seen;
    for (final w in seen) {
      owner.putIfAbsent(w, () => <String>[]).add(screenId);
    }
  }

  // A state holder belongs to the screens that build with it or look it up, so
  // what its methods open is opened from them.
  final holderScreens = <String, List<String>>{
    for (final entry in actions.users.entries)
      entry.key: {
        for (final cls in entry.value) ...?owner[index.ownerWidget(cls.id)],
      }.toList(),
  };

  final edges = <(String, String, int, String), NavEdge>{};
  final external = <(String, int, String), ExternalNav>{};
  final selfNavs = <(String, int, String), SelfNav>{};
  final unresolved = <(String, int), UnresolvedNav>{};
  final resolvedSites = <(String, int)>{};
  // Links written in a top-level function, which belongs to no screen.
  final helperSites = <(String, int)>{};

  final sites = [
    for (final start in table.starts)
      NavSite(
        at: start.at,
        targets: start.screens,
        how: start.how,
        condition: start.condition,
      ),
    ...navigation.sites,
  ];
  for (final site in sites) {
    final file = analysis.project.unitOf(site.at).path;
    final line = analysis.project.lineOf(site.at);
    final widget = _ownerName(analysis, index, site.at);
    final targets = [
      for (final t in site.targets)
        if (screens.containsKey(t.id)) t.id,
    ];
    if (targets.isEmpty) {
      unresolved[(file, line)] = UnresolvedNav(
        widget: widget,
        line: line,
        file: file,
        expression: site.expression,
      );
      continue;
    }
    resolvedSites.add((file, line));
    final function = analysis.project.enclosingFunction(site.at);
    final holder = function?.owner?.id;
    if (function != null && holder == null) helperSites.add((file, line));
    // The taps that lead into the method, when some are known.
    final taps = [
      for (final a in actions.reaching[function?.node] ?? const <UserAction>[])
        if (a.callback != null) a,
    ];
    final tappedScreens = <String, UserAction>{
      for (final a in taps)
        for (final s in owner[index.ownerWidget(a.widget.id)] ?? <String>[])
          s: a,
    };
    var owners = owner[widget] ?? const <String>[];
    final inHolder = owners.isEmpty && holderScreens.containsKey(holder);
    if (inHolder) {
      owners = tappedScreens.isNotEmpty
          ? tappedScreens.keys.toList()
          : holderScreens[holder]!;
    }
    final via =
        site.via ??
        (inHolder ? '${widget.split('__').first}.${function!.name}' : null);
    final ownCallback = callbackOn(analysis, site.at);
    final uses = <NavUse, AstNode>{
      for (final at
          in navigation.helperUses[function?.node] ?? const <AstNode>[])
        (
          file: analysis.project.unitOf(at).path,
          line: analysis.project.lineOf(at),
          cls: _ownerName(analysis, index, at),
        ): at,
    };
    for (final target in targets) {
      // Callers in no known screen, such as a sheet, are still told.
      final elsewhere = [
        for (final use in uses.keys)
          if (owner[use.cls]?.isEmpty ?? true) use,
      ];
      if (owners.isEmpty || elsewhere.isNotEmpty) {
        external[(target, line, file)] = ExternalNav(
          toScreen: target,
          file: file,
          line: line,
          condition: site.condition,
          by: elsewhere,
        );
      }
      for (final from in owners) {
        final by = [
          for (final use in uses.keys)
            if (owner[use.cls]?.contains(from) ?? false) use,
        ];
        if (from == target) {
          selfNavs[(target, line, file)] = SelfNav(
            screen: target,
            file: file,
            line: line,
            by: by,
          );
          continue;
        }
        final tap = inHolder ? tappedScreens[from] : null;
        final tapOn = tap == null ? null : callbackLabel(tap.callback!);
        // Told by the control that calls the helper, when only one does.
        final useOn = by.length == 1
            ? callbackOn(analysis, uses[by.single]!)
            : null;
        edges[(from, target, line, file)] = NavEdge(
          fromScreen: from,
          toScreen: target,
          widget: tap == null ? widget : index.ownerWidget(tap.widget.id),
          via: via,
          line: line,
          file: file,
          how: site.how,
          argument: site.argument,
          label: tap != null
              ? controlText(tap.callback!)
              : by.length == 1
              ? findButtonLabel(index, by.single.cls, by.single.line, useOn)
              : findButtonLabel(index, widget, line, ownCallback),
          callbackOn: tapOn ?? useOn ?? ownCallback,
          by: by,
          condition: findEnclosingBranch(site.at).ifCondition,
        );
      }
    }
  }
  unresolved.removeWhere((key, _) => resolvedSites.contains(key));
  final routeTotal = resolvedSites.length + unresolved.length;

  final steps = analyzeSteps(
    analysis: analysis,
    index: index,
    finder: table.finder,
    screenWidgets: down,
    actions: actions,
  );
  for (final move in steps.unknown) {
    unresolved.putIfAbsent(
      (move.file, move.line),
      () => UnresolvedNav(
        widget: move.widget,
        line: move.line,
        file: move.file,
        expression: move.source,
      ),
    );
  }

  final (:hubs, :unread) = findHubs(
    analysis: analysis,
    index: index,
    table: table,
    navigation: navigation,
    actions: actions,
    owners: owner,
    holderScreens: holderScreens,
    screens: screens.keys.toSet(),
  );
  for (final call in unread) {
    final file = analysis.project.unitOf(call).path;
    final line = analysis.project.lineOf(call);
    if (resolvedSites.contains((file, line))) continue;
    final source = call.toSource();
    unresolved[(file, line)] = UnresolvedNav(
      widget: _ownerName(analysis, index, call),
      line: line,
      file: file,
      expression: source.length > 80 ? source.substring(0, 80) : source,
    );
  }
  // A hub stands for its navigations: only a link written in the screen itself
  // stays an edge.
  final routed = {for (final hub in hubs) ...hub.sites};
  external.removeWhere((key, _) => routed.contains((key.$3, key.$2)));
  edges.removeWhere((key, edge) {
    final place = (key.$4, key.$3);
    return routed.contains(place) &&
        (edge.via != null || helperSites.contains(place));
  });

  return NavigationAnalysis(
    hubs: hubs,
    popups: navigation.popups,
    screens: screens,
    screenWidgets: down,
    widgetOwners: owner,
    pushHelpers: navigation.helpers,
    edges: edges.values.toList(),
    unresolved: unresolved.values.toList(),
    externalNavs: external.values.toList(),
    selfNavs: selfNavs.values.toList(),
    steps: steps.screens,
    screenHolders: {
      for (final screen in screens.keys)
        screen: {
          for (final entry in holderScreens.entries)
            if (entry.value.contains(screen)) entry.key,
        },
    },
    routeTotalCount: routeTotal,
    routeResolvedCount: resolvedSites.length,
  );
}

Map<String, ScreenEntry> _discoverScreens(
  SymbolIndex index,
  RouteTable table,
  NavCalls navigation,
) {
  final screens = <String, ScreenEntry>{};
  void add(ClassInfo cls, String route, String kind, [String? argument]) {
    if (!index.classes.containsKey(cls.id)) return;
    final entry = screens.putIfAbsent(
      cls.id,
      () => ScreenEntry(id: cls.id, route: route, kind: kind),
    );
    entry.argumentType ??= argument;
  }

  // Named paths first, so a screen is shown under its own route.
  final entries = [
    ...table.entries.where((e) => e.path != null),
    ...table.entries.where((e) => e.path == null),
  ];
  for (final entry in entries) {
    for (final cls in entry.screens) {
      add(cls, entry.path ?? entry.system, 'screen', entry.argument);
    }
  }
  for (final cls in navigation.tabs) {
    add(cls, 'tab', 'tab');
  }
  for (final site in navigation.sites.where((s) => s.tab)) {
    for (final cls in site.targets) {
      add(cls, 'tab', 'tab');
    }
  }
  for (final start in table.starts) {
    for (final cls in start.screens) {
      add(cls, start.how, 'screen');
    }
  }
  for (final site in navigation.sites) {
    for (final cls in site.targets) {
      add(cls, 'opened in place', 'pushed', null);
    }
  }
  // A widget named as a tab's screen is one of the app's tabs when nothing
  // builds it as part of another page.
  for (final widget in index.widgets) {
    if (!_tabScreenPattern.hasMatch(widget)) continue;
    final built = table.analysis.calls
        .named(widget)
        .any((call) => call.constructed != null);
    screens.putIfAbsent(
      widget,
      () => built
          ? ScreenEntry(id: widget, route: 'inside a page', kind: 'screen')
          : ScreenEntry(id: widget, route: 'tab', kind: 'tab'),
    );
  }
  return screens;
}

/// The widget, class or top-level function that contains [at].
String _ownerName(Analysis analysis, SymbolIndex index, AstNode at) {
  final cls = analysis.project.enclosingClass(at);
  if (cls != null) return index.ownerWidget(cls.id);
  final function = analysis.project.enclosingFunction(at);
  if (function != null) return function.name;
  final variable = at.thisOrAncestorOfType<TopLevelVariableDeclaration>();
  return variable?.variables.variables.first.name.lexeme ?? 'outside a screen';
}

/// `Widget.onTap` for code written inside that callback argument.
String? callbackOn(Analysis analysis, AstNode at) {
  for (AstNode? node = at; node != null; node = node.parent) {
    if (node is! NamedArgument) continue;
    final label = node.name.lexeme;
    if (!_callbackArgument.hasMatch(label)) continue;
    final invocation = node.parent?.parent;
    if (invocation is InstanceCreationExpression) {
      return '${invocation.constructorName.toSource()}.$label';
    }
    if (invocation is MethodInvocation) {
      final target = invocation.target?.toSource();
      final name = invocation.methodName.name;
      return target == null
          ? '$name.$label'
          : '${truncateNormalized(target, 30)}.$name.$label';
    }
  }
  return null;
}

final RegExp _tabScreenPattern = RegExp(r'TabScreen$');
final RegExp _callbackArgument = RegExp(
  r'^(on[A-Z]\w*|listener|builder|itemBuilder|pageBuilder|create|success)$',
);
