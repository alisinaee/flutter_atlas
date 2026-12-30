/// The overrides and custom views of a project, merged with its map.
library;

import 'package:path/path.dart' as p;

import '../atlas.dart';
import '../diff/finding_id.dart';
import 'count_query.dart';
import 'custom_views.dart';
import 'evidence_check.dart';
import 'override_applier.dart';
import 'overrides.dart';
import 'project_file_loader.dart';
import 'project_problem.dart';
import 'view_resolver.dart';

export 'override_applier.dart' show StaleEntry;
export 'project_problem.dart';

/// What the files of `flutter_atlas/` say, before it meets a map.
class ProjectLayer {
  const ProjectLayer._({
    required this.overrides,
    required this.views,
    required this.problems,
    required this.isEmpty,
  });

  /// A project without a layer.
  static const ProjectLayer empty = ProjectLayer._(
    overrides: Overrides(),
    views: [],
    problems: [],
    isEmpty: true,
  );

  /// Reads the layer of the project at [projectRoot]. Never throws: what is
  /// wrong is listed in [problems]. [knownTabs] are the tabs a view may
  /// name, next to `custom:<id>` of the project's own views.
  factory ProjectLayer.load(
    String projectRoot, {
    Set<String> knownTabs = reportTabs,
  }) {
    final files = loadProjectFiles(projectRoot);
    final problems = [...files.problems];
    var overrides = const Overrides();
    final overridesFile = files.overrides;
    if (overridesFile != null) {
      final json = overridesFile.json;
      if (json == null) {
        problems.add(overridesFile.problem!);
      } else {
        overrides = parseOverrides(
          json,
          file: overridesFile.path,
          problems: problems,
        );
      }
    }
    final tabs = {
      ...knownTabs,
      for (final view in files.views)
        'custom:${p.posix.basenameWithoutExtension(view.path)}',
    };
    final views = <ParsedView>[];
    for (var i = 0; i < files.views.length; i++) {
      final view = parseView(
        files.views[i],
        position: i,
        knownTabs: tabs,
        warnings: problems,
      );
      if (view is BrokenView) problems.addAll(view.errors);
      views.add(view);
    }
    return ProjectLayer._(
      overrides: overrides,
      views: views,
      problems: problems,
      isEmpty: overridesFile == null && views.isEmpty && problems.isEmpty,
    );
  }

  final Overrides overrides;
  final List<ParsedView> views;

  /// Problems that can be seen without a map.
  final List<ProjectProblem> problems;

  /// Whether the project has no layer at all.
  final bool isEmpty;
}

/// A finding the project says is wrong, and why.
class SuppressedFinding {
  const SuppressedFinding(this.finding, this.reason);

  final Finding finding;
  final String reason;

  Map<String, Object?> toJson() => {...finding.toJson(), 'reason': reason};
}

/// Resolved and total of one category, and what overrides answered on top.
class CategoryCoverage {
  const CategoryCoverage({
    required this.total,
    required this.resolved,
    this.byOverride,
  });

  final int total;

  /// Resolved by the scan alone.
  final int resolved;

  /// Answered by overrides; `resolved + byOverride` never exceeds [total].
  /// Null for categories overrides cannot answer.
  final int? byOverride;

  Map<String, Object?> toJson() => {
    'total': total,
    'resolved': resolved,
    if (byOverride != null) 'byOverride': byOverride,
  };
}

/// How many override entries and findings ended up where.
class ProjectStatus {
  const ProjectStatus({
    this.applied = 0,
    this.stale = 0,
    this.invalid = 0,
    this.suppressed = 0,
  });

  /// Screen, edge and request overrides that are in the map.
  final int applied;

  /// Overrides left out because their evidence no longer holds.
  final int stale;

  /// Overrides and suppressions left out because they are wrong.
  final int invalid;

  /// Findings hidden by suppressions.
  final int suppressed;

  Map<String, Object?> toJson() => {
    'applied': applied,
    'stale': stale,
    'invalid': invalid,
    'suppressed': suppressed,
  };
}

/// A map with its project layer applied. The report, `serve` and the MCP
/// server all read this, so they never disagree.
class ProjectView {
  const ProjectView({
    required this.map,
    required this.findings,
    required this.suppressed,
    required this.views,
    required this.coverage,
    required this.problems,
    required this.stale,
    required this.status,
    required this.isEmpty,
  });

  /// The map in the format of `Atlas.map`. Changed items carry
  /// `src: {kind: "override", file, line, reason}`.
  final Map<String, Object?> map;

  /// The findings that are not suppressed.
  final List<Finding> findings;
  final List<SuppressedFinding> suppressed;

  /// Resolved views in file-name order; a broken one is
  /// `{id, title?, error: [...]}`.
  final List<Map<String, Object?>> views;

  /// Static coverage of `files`, `routes`, `api` and `trig`.
  final Map<String, CategoryCoverage> coverage;
  final List<ProjectProblem> problems;
  final List<StaleEntry> stale;
  final ProjectStatus status;

  /// Whether the project has no layer, so output must not change.
  final bool isEmpty;

  /// What the page reads under the key `project`. [map] and [findings] replace
  /// the ones of the atlas and are not repeated here.
  Map<String, Object?> toPayload() => {
    'views': views,
    'coverage': {
      for (final MapEntry(:key, :value) in coverage.entries)
        key: value.toJson(),
    },
    'suppressed': [for (final item in suppressed) item.toJson()],
    'problems': [for (final item in problems) item.toJson()],
    'stale': [for (final item in stale) item.toJson()],
    'status': status.toJson(),
  };
}

/// Merges [layer] into [atlas] without changing [atlas]. Evidence is checked
/// against the sources below [projectRoot].
ProjectView applyProjectLayer(
  Atlas atlas,
  ProjectLayer layer, {
  required String projectRoot,
}) {
  final problems = [...layer.problems];
  final checker = EvidenceChecker(projectRoot);
  final applier = OverrideApplier(
    atlas: atlas,
    checker: checker,
    file: overridesPath,
    problems: problems,
  );
  final map = applier.apply(layer.overrides);
  final suppression = _suppress(
    atlas.findings,
    layer.overrides.suppressions,
    problems,
  );
  final resolver = ViewResolver(
    index: ItemIndex(map: map, findings: suppression.active, code: atlas.code),
    checker: checker,
    problems: problems,
  );
  final views = [for (final view in layer.views) resolver.resolve(view)];
  return ProjectView(
    map: map,
    findings: suppression.active,
    suppressed: suppression.suppressed,
    views: views,
    coverage: _coverage(atlas.map['cov'], {
      'routes': applier.resolvedEdges,
      'api': applier.resolvedApi,
    }),
    problems: problems,
    stale: applier.stale,
    status: ProjectStatus(
      applied: applier.applied,
      stale: applier.stale.length,
      invalid: applier.invalid + layer.overrides.invalidCount,
      suppressed: suppression.suppressed.length,
    ),
    isEmpty: layer.isEmpty,
  );
}

/// Splits [findings] into active and suppressed ones. A finding is suppressed
/// only when every one of its identities is.
({List<Finding> active, List<SuppressedFinding> suppressed}) _suppress(
  List<Finding> findings,
  List<Suppression> suppressions,
  List<ProjectProblem> problems,
) {
  final reasons = {for (final item in suppressions) item.id: item.reason};
  final active = <Finding>[];
  final suppressed = <SuppressedFinding>[];
  final matched = <String>{};
  final partial = <String>{};
  for (final finding in findings) {
    final ids = findingIds(finding).keys.toList();
    final hit = ids.where(reasons.containsKey).toList();
    matched.addAll(hit);
    if (hit.isNotEmpty && hit.length == ids.length) {
      suppressed.add(
        SuppressedFinding(
          finding,
          {for (final id in hit) reasons[id]!}.join('; '),
        ),
      );
    } else {
      partial.addAll(hit);
      active.add(finding);
    }
  }
  for (final item in suppressions) {
    final message = !matched.contains(item.id)
        ? 'no finding has the id "${item.id}"'
        : partial.contains(item.id)
        ? 'the finding of "${item.id}" has more ids, so it is still shown'
        : null;
    if (message != null) {
      problems.add(
        ProjectProblem.warning(overridesPath, message, entry: item.field),
      );
    }
  }
  return (active: active, suppressed: suppressed);
}

/// The static `[total, resolved]` pairs of the map, with what overrides
/// answered capped at what is left open.
Map<String, CategoryCoverage> _coverage(
  Object? cov,
  Map<String, int> byOverride,
) {
  if (cov is! Map) return const {};
  final result = <String, CategoryCoverage>{};
  for (final key in const ['files', 'routes', 'api', 'trig']) {
    if (cov[key] case [final int total, final int resolved]) {
      final answered = byOverride[key];
      result[key] = CategoryCoverage(
        total: total,
        resolved: resolved,
        byOverride: answered?.clamp(0, (total - resolved).clamp(0, total)),
      );
    }
  }
  return result;
}
