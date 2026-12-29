/// Per-category resolution coverage metrics (`resolved of total`).
library;

import 'api_calls.dart';
import 'screens_nav.dart';
import 'state_holders.dart';
import 'symbol_index.dart';

/// Coverage statistics across callbacks, files, routes, API calls, and triggers.
class CoverageStats {
  const CoverageStats({
    required this.callbacks,
    required this.filesTotal,
    required this.filesParsed,
    required this.routesTotal,
    required this.routesResolved,
    required this.apiTotal,
    required this.apiWithUrl,
    required this.triggersTotal,
    required this.triggersTraced,
  });

  final int callbacks;
  final int filesTotal;
  final int filesParsed;
  final int routesTotal;
  final int routesResolved;
  final int apiTotal;
  final int apiWithUrl;
  final int triggersTotal;
  final int triggersTraced;
}

/// Computes per-category coverage counters for the built map.
CoverageStats computeCoverage({
  required SymbolIndex index,
  required NavigationAnalysis navigation,
  required Map<ApiSiteKey, ApiCall> apiCalls,
  required List<UiTrigger> triggers,
}) {
  var callbacks = 0;
  for (final widget in index.widgets) {
    for (final owned in index.widgetOps[widget] ?? const <OwnedOp>[]) {
      for (final entry in owned.op.namedArgs.entries) {
        if (_callbackPropPattern.hasMatch(entry.key) && entry.value != 'null') {
          callbacks++;
        }
      }
    }
  }

  final errorFiles = index.files.where((f) => f.hasError).length;
  final apiWithUrl =
      apiCalls.values.where((a) => a.urlKnown).length;
  final tracedTriggers = triggers.where((t) => t.trace != null).length;

  return CoverageStats(
    callbacks: callbacks,
    filesTotal: index.files.length,
    filesParsed: index.files.length - errorFiles,
    routesTotal: navigation.routeTotalCount,
    routesResolved: navigation.routeResolvedCount,
    apiTotal: apiCalls.length,
    apiWithUrl: apiWithUrl,
    triggersTotal: triggers.length,
    triggersTraced: tracedTriggers,
  );
}

final RegExp _callbackPropPattern = RegExp(r'^on[A-Z]');
