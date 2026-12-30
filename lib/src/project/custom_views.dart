/// The typed content of `flutter_atlas/views/<id>.json`.
library;

import 'count_query.dart';
import 'evidence_check.dart';
import 'json_fields.dart';
import 'project_file_loader.dart';
import 'project_problem.dart';

/// The ids of the report's own tabs, copied from `TABS` in
/// `web/js/01-core.js`. A test keeps the two the same.
const Set<String> reportTabs = {
  'overview',
  'big',
  'journey',
  'map',
  'flows',
  'texts',
  'network',
  'state',
  'data',
  'code',
  'diagrams',
  'packages',
  'platforms',
  'health',
  'coverage',
};

/// The most blocks one view may have.
const int maxBlocks = 30;

/// The most rows one table may have.
const int maxRows = 500;

/// The group of a view that names none.
const String defaultViewGroup = 'Project views';

final RegExp _viewId = RegExp(r'^[a-z][a-z0-9_]{0,39}$');

/// A view file, usable or not.
sealed class ParsedView {
  const ParsedView({required this.id, required this.file});

  /// Unique among the views of a project.
  final String id;

  /// Project-relative path of the view file.
  final String file;
}

/// A view whose every block is well formed.
class CustomView extends ParsedView {
  const CustomView({
    required super.id,
    required super.file,
    required this.title,
    required this.group,
    required this.blocks,
  });

  final String title;
  final String group;
  final List<ViewBlock> blocks;
}

/// A view that shows its errors instead of its blocks.
class BrokenView extends ParsedView {
  const BrokenView({
    required super.id,
    required super.file,
    required this.errors,
    this.title,
  });

  final String? title;

  /// Never empty.
  final List<ProjectProblem> errors;

  Map<String, Object?> toJson() => {
    'id': id,
    if (title != null) 'title': title,
    'error': [for (final error in errors) error.message],
  };
}

/// One block of a view.
sealed class ViewBlock {
  const ViewBlock({required this.field, this.title});

  /// Where the block is in the file, such as `blocks[2]`.
  final String field;
  final String? title;

  /// The `type` the block has in its file.
  String get type;
}

/// A row of numbers.
class KpiRowBlock extends ViewBlock {
  const KpiRowBlock({required super.field, required this.items, super.title});

  final List<KpiItem> items;

  @override
  String get type => 'kpi_row';
}

/// One number: counted from the map, or written with its evidence.
class KpiItem {
  const KpiItem({
    required this.field,
    required this.label,
    this.count,
    this.value,
    this.evidence,
    this.tab,
  });

  final String field;
  final String label;

  /// Set when [value] is null.
  final CountQuery? count;

  /// A number or text; needs [evidence].
  final Object? value;
  final EvidenceRef? evidence;

  /// The tab the number links to.
  final String? tab;
}

/// Prose. The page shows any HTML in it as text.
class MarkdownBlock extends ViewBlock {
  const MarkdownBlock({
    required super.field,
    required this.content,
    super.title,
  });

  final String content;

  @override
  String get type => 'markdown';
}

/// One cell of a table.
sealed class TableCell {
  const TableCell();
}

/// Text, a number or a flag written in the view file.
class ValueCell extends TableCell {
  const ValueCell(this.value);

  final Object value;
}

/// A link to a line of the project.
class EvidenceCell extends TableCell {
  const EvidenceCell(this.field, this.evidence, [this.label]);

  final String field;
  final EvidenceRef evidence;
  final String? label;
}

/// A table with a heading per column.
class DataTableBlock extends ViewBlock {
  const DataTableBlock({
    required super.field,
    required this.columns,
    required this.rows,
    super.title,
  });

  final List<String> columns;

  /// Every row has as many cells as there are [columns].
  final List<List<TableCell>> rows;

  @override
  String get type => 'data_table';
}

/// The mapped requests that pass a filter.
class EndpointListBlock extends ViewBlock {
  const EndpointListBlock({
    required super.field,
    required this.filter,
    super.title,
  });

  /// Keys out of [endpointFilterKeys].
  final Map<String, String> filter;

  @override
  String get type => 'endpoint_list';
}

/// Links to lines of the project.
class FileLinksBlock extends ViewBlock {
  const FileLinksBlock({
    required super.field,
    required this.items,
    super.title,
  });

  final List<EvidenceCell> items;

  @override
  String get type => 'file_links';
}

/// A node of a flow graph: a mapped screen, or a label with evidence.
class GraphNode {
  const GraphNode({
    required this.field,
    required this.id,
    this.screen,
    this.label,
    this.evidence,
  });

  final String field;
  final String id;
  final String? screen;
  final String? label;
  final EvidenceRef? evidence;
}

/// An arrow between two declared nodes.
class GraphEdge {
  const GraphEdge({required this.from, required this.to, this.label});

  final String from;
  final String to;
  final String? label;
}

/// A small graph drawn by the view.
class FlowGraphBlock extends ViewBlock {
  const FlowGraphBlock({
    required super.field,
    required this.nodes,
    required this.edges,
    super.title,
  });

  final List<GraphNode> nodes;
  final List<GraphEdge> edges;

  @override
  String get type => 'flow_graph';
}

/// One card of a grid.
class GridCard {
  const GridCard({
    required this.field,
    required this.title,
    this.text,
    this.screen,
    this.tab,
    this.evidence,
  });

  final String field;
  final String title;
  final String? text;
  final String? screen;
  final String? tab;
  final EvidenceRef? evidence;
}

/// A grid of short cards.
class CardGridBlock extends ViewBlock {
  const CardGridBlock({required super.field, required this.items, super.title});

  final List<GridCard> items;

  @override
  String get type => 'card_grid';
}

/// Reads one view file. Errors end up in the returned [BrokenView], warnings
/// in [warnings]. [position] names a view whose file name is no usable id.
ParsedView parseView(
  ProjectFile file, {
  required List<ProjectProblem> warnings,
  int position = 0,
  Set<String> knownTabs = reportTabs,
}) {
  final id = _viewId.hasMatch(file.stem) ? file.stem : 'invalid_$position';
  final json = file.json;
  if (json == null) {
    return BrokenView(id: id, file: file.path, errors: [file.problem!]);
  }
  return _ViewParser(file, id, knownTabs, warnings).parse(json);
}

class _ViewParser {
  _ViewParser(this.file, this.id, this.knownTabs, this.warnings);

  final ProjectFile file;
  final String id;
  final Set<String> knownTabs;
  final List<ProjectProblem> warnings;
  final List<ProjectProblem> errors = [];
  String? _title;

  ParsedView parse(Map<String, Object?> json) {
    final fields = JsonFields.of(json, '');
    final blocks = <ViewBlock>[];
    var group = defaultViewGroup;
    try {
      _warnUnknown(fields, const {'schema', 'id', 'title', 'group', 'blocks'});
      _title = fields.string('title');
      _checkId(fields);
      group = fields.optionalString('group') ?? defaultViewGroup;
      final values = fields.list('blocks');
      if (values.length > maxBlocks) {
        throw FieldError('blocks', 'at most $maxBlocks blocks are allowed');
      }
      for (var i = 0; i < values.length; i++) {
        _addBlock(blocks, values[i], i);
      }
    } on FieldError catch (error) {
      _fail(error, 'field "${error.field}"');
    }
    if (errors.isNotEmpty) {
      return BrokenView(id: id, file: file.path, title: _title, errors: errors);
    }
    return CustomView(
      id: id,
      file: file.path,
      title: _title!,
      group: group,
      blocks: blocks,
    );
  }

  void _checkId(JsonFields fields) {
    final declared = fields.string('id');
    if (!_viewId.hasMatch(declared)) {
      throw const FieldError(
        'id',
        'must start with a letter and hold only a-z, 0-9 and _, '
            'at most 40 characters',
      );
    }
    if (declared != file.stem) {
      throw FieldError('id', '"$declared" must equal the file name');
    }
  }

  void _addBlock(List<ViewBlock> blocks, Object? value, int index) {
    var type = '?';
    try {
      final fields = JsonFields.of(value, 'blocks[$index]');
      type = fields.string('type');
      blocks.add(_block(fields, type));
    } on FieldError catch (error) {
      final inner = error.field.replaceFirst('blocks[$index]', '');
      final name = inner.startsWith('.') ? inner.substring(1) : inner;
      _fail(
        error,
        'block $index ($type)${name.isEmpty ? '' : ', field "$name"'}',
      );
    }
  }

  void _fail(FieldError error, String place) => errors.add(
    ProjectProblem.error(
      file.path,
      'view "$id", $place: ${error.message}',
      entry: error.field,
    ),
  );

  void _warn(String field, String message) => warnings.add(
    ProjectProblem.warning(file.path, 'view "$id": $message', entry: field),
  );

  void _warnUnknown(JsonFields fields, Set<String> known) {
    for (final key in fields.unknownKeys(known)) {
      _warn(fields.at(key), 'unknown key "$key"');
    }
  }

  ViewBlock _block(JsonFields fields, String type) => switch (type) {
    'kpi_row' => _kpiRow(fields),
    'markdown' => _markdown(fields),
    'data_table' => _table(fields),
    'endpoint_list' => _endpoints(fields),
    'file_links' => _fileLinks(fields),
    'flow_graph' => _graph(fields),
    'card_grid' => _cards(fields),
    _ => throw FieldError(fields.at('type'), 'unknown block type "$type"'),
  };

  /// The block's optional title, after checking its [keys].
  String? _head(JsonFields fields, Set<String> keys) {
    _warnUnknown(fields, {...keys, 'type', 'title'});
    return fields.optionalString('title');
  }

  KpiRowBlock _kpiRow(JsonFields fields) => KpiRowBlock(
    field: fields.path,
    title: _head(fields, const {'items'}),
    items: [for (final item in fields.objects('items')) _kpi(item)],
  );

  KpiItem _kpi(JsonFields fields) {
    _warnUnknown(fields, const {'label', 'count', 'value', 'evidence', 'tab'});
    final value = fields.json['value'];
    if (fields.has('count') == (value != null)) {
      throw FieldError(fields.path, 'needs either "count" or "value"');
    }
    if (value != null && value is! num && value is! String) {
      throw FieldError(fields.at('value'), 'must be a number or a string');
    }
    return KpiItem(
      field: fields.path,
      label: fields.string('label'),
      count: value == null
          ? CountQuery.fromFields(fields.object('count'))
          : null,
      value: value,
      evidence: value == null ? null : _evidence(fields.object('evidence')),
      tab: _tab(fields),
    );
  }

  String? _tab(JsonFields fields) {
    final tab = fields.optionalString('tab');
    if (tab == null || knownTabs.contains(tab)) return tab;
    throw FieldError(fields.at('tab'), 'unknown tab "$tab"');
  }

  EvidenceRef _evidence(JsonFields fields, [Set<String> extra = const {}]) {
    _warnUnknown(fields, {...EvidenceRef.keys, ...extra});
    return EvidenceRef.fromFields(fields);
  }

  MarkdownBlock _markdown(JsonFields fields) {
    final title = _head(fields, const {'content'});
    final content = fields.string('content');
    for (final match in _linkTarget.allMatches(content)) {
      final url = match[1] ?? match[2]!;
      if (!url.startsWith('https://')) {
        _warn(
          fields.at('content'),
          'only https links are shown as links, not "$url"',
        );
      }
    }
    return MarkdownBlock(field: fields.path, title: title, content: content);
  }

  /// The target of `[text](target)` or of `<scheme:target>`.
  static final RegExp _linkTarget = RegExp(
    r'\]\(\s*<?([^)\s>]*)|<([A-Za-z][A-Za-z0-9+.-]+:[^>\s]*)>',
  );

  DataTableBlock _table(JsonFields fields) {
    final title = _head(fields, const {'columns', 'rows'});
    final columns = fields.list('columns');
    if (columns.isEmpty || columns.any((column) => column is! String)) {
      throw FieldError(fields.at('columns'), 'must be a list of strings');
    }
    final rows = fields.list('rows');
    if (rows.length > maxRows) {
      throw FieldError(fields.at('rows'), 'at most $maxRows rows are allowed');
    }
    return DataTableBlock(
      field: fields.path,
      title: title,
      columns: columns.cast<String>().toList(),
      rows: [
        for (var i = 0; i < rows.length; i++)
          _row(rows[i], '${fields.at('rows')}[$i]', columns.length),
      ],
    );
  }

  List<TableCell> _row(Object? row, String path, int width) {
    if (row is! List<Object?> || row.length != width) {
      throw FieldError(path, 'must be a list of $width cells');
    }
    return [for (var i = 0; i < width; i++) _cell(row[i], '$path[$i]')];
  }

  TableCell _cell(Object? value, String path) => switch (value) {
    String() || num() || bool() => ValueCell(value!),
    _ => _link(JsonFields.of(value, path)),
  };

  EvidenceCell _link(JsonFields fields) => EvidenceCell(
    fields.path,
    _evidence(fields, const {'label'}),
    fields.optionalString('label'),
  );

  EndpointListBlock _endpoints(JsonFields fields) => EndpointListBlock(
    field: fields.path,
    title: _head(fields, const {'filter'}),
    filter: fields.has('filter')
        ? readFilters(fields.object('filter'), endpointFilterKeys)
        : const {},
  );

  FileLinksBlock _fileLinks(JsonFields fields) => FileLinksBlock(
    field: fields.path,
    title: _head(fields, const {'items'}),
    items: [for (final item in fields.objects('items')) _link(item)],
  );

  FlowGraphBlock _graph(JsonFields fields) {
    final title = _head(fields, const {'nodes', 'edges'});
    final ids = <String>{};
    final nodes = [
      for (final node in fields.objects('nodes')) _node(node, ids),
    ];
    final edges = <GraphEdge>[];
    for (final edge
        in fields.has('edges')
            ? fields.objects('edges')
            : const <JsonFields>[]) {
      _warnUnknown(edge, const {'from', 'to', 'label'});
      for (final end in const ['from', 'to']) {
        if (!ids.contains(edge.string(end))) {
          throw FieldError(
            edge.at(end),
            '"${edge.string(end)}" is not a declared node',
          );
        }
      }
      edges.add(
        GraphEdge(
          from: edge.string('from'),
          to: edge.string('to'),
          label: edge.optionalString('label'),
        ),
      );
    }
    return FlowGraphBlock(
      field: fields.path,
      title: title,
      nodes: nodes,
      edges: edges,
    );
  }

  GraphNode _node(JsonFields fields, Set<String> ids) {
    _warnUnknown(fields, const {'id', 'screen', 'label', 'evidence'});
    final id = fields.string('id');
    if (!ids.add(id)) {
      throw FieldError(fields.at('id'), '"$id" is used by two nodes');
    }
    final screen = fields.optionalString('screen');
    if (screen == null && !(fields.has('label') && fields.has('evidence'))) {
      throw FieldError(
        fields.path,
        'needs a "screen", or a "label" with "evidence"',
      );
    }
    return GraphNode(
      field: fields.path,
      id: id,
      screen: screen,
      label: fields.optionalString('label'),
      evidence: fields.has('evidence')
          ? _evidence(fields.object('evidence'))
          : null,
    );
  }

  CardGridBlock _cards(JsonFields fields) => CardGridBlock(
    field: fields.path,
    title: _head(fields, const {'items'}),
    items: [for (final item in fields.objects('items')) _card(item)],
  );

  GridCard _card(JsonFields fields) {
    const keys = {'title', 'text', 'screen', 'tab', 'evidence'};
    _warnUnknown(fields, keys);
    return GridCard(
      field: fields.path,
      title: fields.string('title'),
      text: fields.optionalString('text'),
      screen: fields.optionalString('screen'),
      tab: _tab(fields),
      evidence: fields.has('evidence')
          ? _evidence(fields.object('evidence'))
          : null,
    );
  }
}
