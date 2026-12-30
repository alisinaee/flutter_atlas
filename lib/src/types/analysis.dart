/// The type table and its helpers bundled for the map stage.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../scan/parsed_sources.dart';
import 'calls.dart';
import 'evaluator.dart';
import 'project.dart';
import 'resolver.dart';

export 'calls.dart';
export 'evaluator.dart';
export 'project.dart';
export 'resolver.dart';

/// A loaded project with its resolver, call index and evaluator.
class Analysis {
  Analysis(this.project) : resolver = Resolver(project) {
    calls = CallIndex(project, resolver);
    evaluator = Evaluator(project, resolver, calls);
  }

  /// Analyses the project at [root], reusing [sources] of it when given.
  factory Analysis.load(String root, {ParsedSources? sources}) =>
      Analysis(Project.load(root, sources: sources));

  /// Analyses `path -> content` pairs, for tests.
  factory Analysis.fromSources(Map<String, String> sources) =>
      Analysis(Project.fromSources(sources));

  /// Property reads of the given names.
  Iterable<({Expression node, Expression target, String name})> memberReads(
    Set<String> names,
  ) => calls.memberReads.where((r) => names.contains(r.name));

  final Project project;
  final Resolver resolver;
  late final CallIndex calls;
  late final Evaluator evaluator;
}
