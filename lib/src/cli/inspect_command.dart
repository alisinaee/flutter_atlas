import 'dart:convert';

import '../export/openapi_url.dart';
import '../mcp/atlas_index.dart';
import '../scan/atlas_exception.dart';
import '../scan/project_finder.dart';
import '../scan/saved_map.dart';
import 'cli_context.dart';
import 'output.dart';

const String _gaps = 'gaps';

const List<String> _kinds = [
  'screens',
  'state',
  'api',
  'storage',
  'models',
  'overlays',
  'packages',
  'files',
  'findings',
  _gaps,
];

/// The most items the index returns at once.
const int _pageSize = 200;

/// `flutter_atlas inspect`
class InspectCommand extends AtlasCommand {
  InspectCommand(super.context) {
    argParser
      ..addFlag('json', negatable: false, help: 'Print JSON.')
      ..addOption('project', defaultsTo: '.', help: 'The project folder.');
  }

  @override
  String get name => 'inspect';

  @override
  String get description =>
      'Print what the saved map knows. Kinds: ${_kinds.join(', ')}.';

  @override
  String get invocation => 'flutter_atlas inspect <kind> [id] [--json]';

  @override
  Future<int> run() async {
    final rest = argResults!.rest;
    if (rest.isEmpty || rest.length > 2 || !_kinds.contains(rest.first)) {
      usageException('Pass a kind, one of: ${_kinds.join(', ')}.');
    }
    final kind = rest.first;
    final id = rest.length == 2 ? rest[1] : null;
    final index = _openIndex();
    final Map<String, Object?> result;
    try {
      result = {
        ...kind == _gaps
            ? _gapList(index, id)
            : id == null
            ? _listAll(index, kind)
            : index.getItem(kind: kind, id: id),
        // Also true for files added since the scan, which the index misses.
        'stale': _outOfDate,
      };
    } on ToolInputException catch (error) {
      throw AtlasException(error.message);
    }
    if (argResults!.flag('json')) {
      context.out.writeln(jsonEncode(result));
    } else {
      _print(result);
    }
    return 0;
  }

  bool _outOfDate = false;

  /// The index of the saved map, with a warning when it is out of date.
  AtlasIndex _openIndex() {
    final project = findProject(argResults!.option('project')!);
    final config = loadConfig(project);
    final atlas = loadSavedMap(outputFolder(project, null));
    if (atlas == null) {
      throw AtlasException(
        'No map in ${project.root}. Run "flutter_atlas scan" first.',
      );
    }
    _outOfDate = isSavedMapStale(atlas, project.root, config);
    if (_outOfDate) {
      context.err.writeln(
        'Warning: the map is out of date. Run "flutter_atlas scan".',
      );
    }
    return AtlasIndex(atlas: atlas, projectRoot: project.root);
  }

  Map<String, Object?> _listAll(AtlasIndex index, String kind) {
    final items = <Object?>[];
    Map<String, Object?> page;
    String? cursor;
    do {
      page = index.listItems(kind: kind, limit: _pageSize, cursor: cursor);
      items.addAll(page['items']! as List<Object?>);
      cursor = page['nextCursor'] as String?;
    } while (cursor != null);
    return {'kind': kind, 'count': items.length, 'items': items};
  }

  /// What the scan could not resolve; [id] narrows it to a file or a
  /// `file:line`.
  Map<String, Object?> _gapList(AtlasIndex index, String? id) {
    final items = [
      for (final gap in index.gaps(isUnresolvedUrl: _hasNoPath))
        if (id == null ||
            gap['file'] == id ||
            '${gap['file']}:${gap['line']}' == id)
          gap,
    ];
    return {
      'kind': _gaps,
      'count': items.length,
      'items': items,
      'coverage': index.coverage(),
    };
  }

  bool _hasNoPath(String url) => parseAppUrl(url).problem != null;

  void _print(Map<String, Object?> result) {
    final out = context.out;
    if (result['item'] != null) {
      // Project text is escaped by the encoder.
      out.writeln(const JsonEncoder.withIndent('  ').convert(result));
      return;
    }
    for (final item in result['items']! as List<Object?>) {
      out.writeln(oneLine(_line(item! as Map<String, Object?>)));
    }
    out.writeln('${result['count']} ${result['kind']}');
    final coverage = result['coverage'];
    if (coverage is Map) {
      out.writeln('Coverage (resolved of total):');
      for (final MapEntry(:key, :value) in coverage.entries) {
        if (value case {'resolved': final int done, 'total': final int total}) {
          out.writeln('  $key: $done of $total');
        }
      }
    }
  }

  /// The telling fields of [item] and its place, on one line.
  String _line(Map<String, Object?> item) {
    final words = [
      for (final key in const [
        'gap',
        'severity',
        'rule',
        'id',
        'title',
        'kind',
        'route',
        'operation',
        'key',
        'verb',
        'url',
        'widget',
        'text',
      ])
        // Findings carry their place in the id; the title says more.
        if (item[key] != null && !(key == 'id' && item['rule'] != null))
          '${item[key]}',
    ];
    final line = item['line'] == null ? '' : ':${item['line']}';
    return '${words.join('  ')}  (${item['file']}$line)';
  }
}
