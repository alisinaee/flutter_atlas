/// The project's routes, whatever system declares them.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../../types/analysis.dart';
import 'app_widgets.dart';
import 'auto_route.dart';
import 'beamer.dart';
import 'fluro.dart';
import 'generate_route.dart';
import 'getx.dart';
import 'go_router.dart';
import 'navigator_pages.dart';
import 'qlevar.dart';
import 'routemaster.dart';
import 'screen_finder.dart';

/// One declared route.
class RouteEntry {
  RouteEntry({
    required this.screens,
    required this.system,
    required this.at,
    this.path,
    this.name,
    this.prefix = false,
    this.argument,
  });

  final Set<ClassInfo> screens;
  final String system;
  final AstNode at;

  /// Path pattern, with `:x` or `{x}` segments for parameters.
  final String? path;

  /// The name used by named navigation.
  final String? name;

  /// Whether longer paths also reach this route.
  final bool prefix;

  /// Type the screen casts its route argument to.
  final String? argument;
}

/// A screen the application shows on its own: the home, the initial route, a
/// redirect or the fallback page.
class AppStart {
  AppStart(this.at, this.screens, this.how, {this.condition});

  /// The test under which this screen is the one shown.
  final String? condition;

  final AstNode at;
  final Set<ClassInfo> screens;
  final String how;
}

/// All routes and start screens of a project.
class RouteTable {
  RouteTable(this.analysis) : finder = ScreenFinder(analysis);

  /// Reads every supported routing system.
  factory RouteTable.build(Analysis analysis) {
    final table = RouteTable(analysis);
    // Generated route classes are needed to look into other declarations.
    readAutoRoute(table);
    readGoRouter(table);
    readFluro(table);
    readGetX(table);
    readBeamer(table);
    readRoutemaster(table);
    readQlevar(table);
    readGeneratedRoutes(table);
    readNavigatorPages(table);
    readAppWidgets(table);
    table._resolvePending();
    return table;
  }

  final Analysis analysis;
  final ScreenFinder finder;
  final List<RouteEntry> entries = [];
  final List<AppStart> starts = [];
  final List<({AstNode at, Text path, String how})> _pending = [];

  /// Whether some router already named its initial location.
  bool hasInitialLocation = false;

  /// Adds [entry] unless it shows nothing.
  void add(RouteEntry entry) {
    if (entry.screens.isNotEmpty) entries.add(entry);
  }

  /// Records that [at] sends the user to [path] without a navigation call.
  void startAt(AstNode at, Text path, String how) =>
      _pending.add((at: at, path: path, how: how));

  void _resolvePending() {
    for (final start in _pending) {
      final screens = resolve(start.path);
      if (screens.isNotEmpty) {
        starts.add(AppStart(start.at, screens, start.how));
      }
    }
  }

  static final RegExp _hole = RegExp(r'\{[^{}]*\}');
  static final RegExp _query = RegExp('[?#]');

  static List<String> _segments(String path) => path
      .replaceAll(_hole, '{}')
      .split(_query)
      .first
      .split('/')
      .where((s) => s.isNotEmpty)
      // `collection$query`: what follows the name is not part of it.
      .map(
        (s) =>
            s.length > 2 && s.endsWith('{}') ? s.substring(0, s.length - 2) : s,
      )
      .toList();

  static bool _isParameter(String segment) =>
      segment.startsWith(':') || segment == '{}' || segment == '*';

  /// The screens of the routes that [value] names, best matches only.
  Set<ClassInfo> resolve(Text value) {
    final named = {
      for (final e in entries)
        if (e.name == value.text) ...e.screens,
    };
    if (named.isNotEmpty) return named;
    if (value.isUnknown) return const {};

    final wanted = _segments(value.text);
    var best = -1;
    final screens = <ClassInfo>{};
    for (final entry in entries) {
      final path = entry.path;
      if (path == null) continue;
      final score = _match(_segments(path), wanted, entry.prefix);
      if (score == null || score < best) continue;
      if (score > best) screens.clear();
      best = score;
      screens.addAll(entry.screens);
    }
    return screens.isEmpty ? _appended(wanted) : screens;
  }

  /// `'$currentPath/video/1'`: the path added to wherever the user already is
  /// names the routes that end the same way.
  Set<ClassInfo> _appended(List<String> wanted) {
    if (wanted.length < 2 || wanted.first != '{}') return const {};
    final tail = wanted.sublist(1);
    // The first added segment has to be a route's own word.
    if (_isParameter(tail.first)) return const {};
    return {
      for (final entry in entries)
        if (entry.path != null)
          if (_segments(entry.path!) case final pattern
              when pattern.length >= tail.length &&
                  pattern[pattern.length - tail.length] == tail.first &&
                  _match(
                        pattern.sublist(pattern.length - tail.length),
                        tail,
                        false,
                      ) !=
                      null)
            ...entry.screens,
    };
  }

  /// Higher is more specific; `null` when the pattern does not match.
  int? _match(List<String> pattern, List<String> value, bool prefix) {
    if (value.length < pattern.length) return null;
    if (value.length > pattern.length && !prefix) return null;
    var score = pattern.length == value.length ? 1 : 0;
    for (var i = 0; i < pattern.length; i++) {
      if (pattern[i] == value[i] && value[i] != '{}') {
        score += 4;
      } else if (_isParameter(pattern[i])) {
        score += 1;
      } else {
        return null;
      }
    }
    return score;
  }

  /// Joins a child path to its parent, as nested routes do.
  static String join(String parent, String child) {
    if (child.startsWith('/') || parent.isEmpty) return child;
    if (child.isEmpty) return parent;
    return parent.endsWith('/') ? '$parent$child' : '$parent/$child';
  }

  /// The type that a builder casts the route arguments to.
  static String? argumentType(AstNode builder) {
    final match = RegExp(
      r'(?:arguments|\bextra)!? as (\w+(?:<[\w, ]+>)?)',
    ).firstMatch(builder.toSource());
    return match?[1];
  }
}
