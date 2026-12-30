/// Turns parsed views into the JSON the report draws.
library;

import 'count_query.dart';
import 'custom_views.dart';
import 'evidence_check.dart';
import 'json_fields.dart';
import 'project_problem.dart';

/// Fills in counts, endpoint lists and evidence states against the map of a
/// project view.
class ViewResolver {
  ViewResolver({
    required this.index,
    required this.checker,
    required this.problems,
  }) : _screens = {for (final screen in index.items('screens')) screen['id']};

  final ItemIndex index;
  final EvidenceChecker checker;

  /// Receives stale evidence and references to nothing.
  final List<ProjectProblem> problems;
  final Set<Object?> _screens;

  /// The resolved view, or `{id, title?, error: [...]}`.
  Map<String, Object?> resolve(ParsedView view) => switch (view) {
    BrokenView() => view.toJson(),
    CustomView() => _resolveView(view),
  };

  Map<String, Object?> _resolveView(CustomView view) {
    final errors = <ProjectProblem>[];
    final blocks = <Map<String, Object?>>[];
    for (var i = 0; i < view.blocks.length; i++) {
      final block = view.blocks[i];
      try {
        blocks.add({
          'type': block.type,
          if (block.title != null) 'title': block.title,
          ..._content(view, block),
        });
      } on FieldError catch (error) {
        final name = error.field.replaceFirst('${block.field}.', '');
        errors.add(
          ProjectProblem.error(
            view.file,
            'view "${view.id}", block $i (${block.type}), '
            'field "$name": ${error.message}',
            entry: error.field,
          ),
        );
      }
    }
    if (errors.isEmpty) {
      return {
        'id': view.id,
        'title': view.title,
        'group': view.group,
        'blocks': blocks,
      };
    }
    problems.addAll(errors);
    return BrokenView(
      id: view.id,
      file: view.file,
      title: view.title,
      errors: errors,
    ).toJson();
  }

  Map<String, Object?> _content(CustomView view, ViewBlock block) =>
      switch (block) {
        KpiRowBlock() => {
          'items': [for (final item in block.items) _kpi(view, item)],
        },
        MarkdownBlock() => {'content': block.content},
        DataTableBlock() => {
          'columns': block.columns,
          'rows': [
            for (final row in block.rows)
              [for (final cell in row) _cell(view, cell)],
          ],
        },
        EndpointListBlock() => _endpoints(view, block),
        FileLinksBlock() => {
          'items': [for (final item in block.items) _cell(view, item)],
        },
        FlowGraphBlock() => _graph(view, block),
        CardGridBlock() => {
          'items': [for (final card in block.items) _card(view, card)],
        },
      };

  Map<String, Object?> _kpi(CustomView view, KpiItem item) {
    final count = item.count;
    if (count != null) _checkArea(view, item.field, count.filters);
    return {
      'label': item.label,
      'value': count == null ? item.value : index.count(count),
      'computed': count != null,
      if (item.tab != null) 'tab': item.tab,
      if (item.evidence != null)
        'evidence': _evidence(view, item.field, item.evidence!),
    };
  }

  Object? _cell(CustomView view, TableCell cell) => switch (cell) {
    ValueCell() => cell.value,
    EvidenceCell() => {
      ..._evidence(view, cell.field, cell.evidence),
      if (cell.label != null) 'label': cell.label,
    },
  };

  Map<String, Object?> _endpoints(CustomView view, EndpointListBlock block) {
    _checkArea(view, block.field, block.filter);
    return {'filter': block.filter, 'items': index.endpoints(block.filter)};
  }

  Map<String, Object?> _graph(CustomView view, FlowGraphBlock block) => {
    'nodes': [
      for (final node in block.nodes)
        {
          'id': node.id,
          if (node.screen != null)
            'screen': _screen(node.screen!, '${node.field}.screen'),
          if ((node.label ?? node.screen) != null)
            'label': node.label ?? node.screen,
          if (node.evidence != null)
            'evidence': _evidence(view, node.field, node.evidence!),
        },
    ],
    'edges': [
      for (final edge in block.edges)
        {
          'from': edge.from,
          'to': edge.to,
          if (edge.label != null) 'label': edge.label,
        },
    ],
  };

  Map<String, Object?> _card(CustomView view, GridCard card) => {
    'title': card.title,
    if (card.text != null) 'text': card.text,
    if (card.screen != null)
      'screen': _screen(card.screen!, '${card.field}.screen'),
    if (card.tab != null) 'tab': card.tab,
    if (card.evidence != null)
      'evidence': _evidence(view, card.field, card.evidence!),
  };

  String _screen(String id, String field) {
    if (_screens.contains(id)) return id;
    throw FieldError(field, 'the map has no screen "$id"');
  }

  void _checkArea(CustomView view, String field, Map<String, String> filters) {
    final area = filters['area'];
    if (area == null || index.areas.contains(area)) return;
    problems.add(
      ProjectProblem.warning(
        view.file,
        'view "${view.id}": the project has no area "$area"',
        entry: field,
      ),
    );
  }

  Map<String, Object?> _evidence(
    CustomView view,
    String field,
    EvidenceRef ref,
  ) {
    final check = checker.check(ref);
    if (check.state == EvidenceState.invalid) {
      throw FieldError(field, check.message!);
    }
    if (check.message != null) {
      problems.add(
        ProjectProblem.warning(
          view.file,
          'view "${view.id}": ${check.message}',
          entry: field,
          line: check.line,
        ),
      );
    }
    return {'file': ref.file, 'line': check.line, 'state': check.state.name};
  }
}
