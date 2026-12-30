/// Numbers a view takes from the map instead of copying them.
library;

import '../atlas.dart';
import 'json_fields.dart';

/// The filters each kind of count accepts.
const Map<String, Set<String>> countFilters = {
  'screens': {'pathPrefix', 'area'},
  'edges': {'area'},
  'api': {'pathPrefix', 'method', 'area'},
  'models': {'area'},
  'storage': {'area'},
  'findings': {'severity', 'rule', 'area'},
  'logic': {'area'},
};

/// The keys of an endpoint filter.
const Set<String> endpointFilterKeys = {'pathPrefix', 'method', 'area'};

/// A kind of item and the filters that narrow it.
///
/// `pathPrefix` is the start of a screen's route or of a request's path,
/// without its host. `area` is the area of the file that holds the item.
class CountQuery {
  const CountQuery(this.kind, [this.filters = const {}]);

  /// Reads `{kind, ...filters}`.
  factory CountQuery.fromFields(JsonFields fields) {
    final kind = fields.string('kind');
    final allowed = countFilters[kind];
    if (allowed == null) {
      throw FieldError(
        fields.at('kind'),
        'unknown kind "$kind"; use ${countFilters.keys.join(', ')}',
      );
    }
    return CountQuery(
      kind,
      readFilters(fields, allowed, ignore: const {'kind'}),
    );
  }

  final String kind;
  final Map<String, String> filters;
}

/// The filters of [fields]. A key outside [allowed] is an error, because
/// ignoring it would show a wrong number.
Map<String, String> readFilters(
  JsonFields fields,
  Set<String> allowed, {
  Set<String> ignore = const {},
}) {
  final unknown = fields.unknownKeys({...allowed, ...ignore});
  if (unknown.isNotEmpty) {
    throw FieldError(
      fields.at(unknown.first),
      'unknown filter; use ${allowed.join(', ')}',
    );
  }
  return {
    for (final key in allowed)
      if (fields.has(key)) key: fields.string(key),
  };
}

/// The path of a mapped URL, without a `scheme://host` or `{base}` in front.
String urlPath(String url) => url.replaceFirst(_urlOrigin, '');

final RegExp _urlOrigin = RegExp(r'^(\w+://[^/?]*|\{[^}]*\}(?=/))');

/// The items of a map that counts and endpoint lists look at.
class ItemIndex {
  ItemIndex({
    required this.map,
    required this.findings,
    required Map<String, Object?> code,
  }) : fileAreas = {
         for (final file in _objects(code['files']))
           if (file['f'] is String && file['a'] is String)
             file['f']! as String: file['a']! as String,
       };

  final Map<String, Object?> map;

  /// Findings that are not suppressed.
  final List<Finding> findings;

  /// Area of every scanned file.
  final Map<String, String> fileAreas;

  /// Every area of the project.
  Set<String> get areas => fileAreas.values.toSet();

  static List<Map<String, Object?>> _objects(Object? list) =>
      list is List<Object?>
      ? list.whereType<Map<String, Object?>>().toList()
      : const [];

  /// The objects of the map list at [key].
  List<Map<String, Object?>> items(String key) => _objects(map[key]);

  String? areaOf(Map<String, Object?> item) =>
      item['area'] as String? ?? fileAreas[item['f']];

  int count(CountQuery query) {
    final filters = query.filters;
    return switch (query.kind) {
      'findings' => _countFindings(filters),
      'api' => endpoints(filters).length,
      // The map lists only some of the models but knows how many there are.
      'models' when filters.isEmpty =>
        map['nmodel'] as int? ?? items('models').length,
      'storage' => _inArea('store', filters).length,
      'screens' => _screens(filters).length,
      _ => _inArea(query.kind, filters).length,
    };
  }

  /// Positions in `map.api` of the requests that pass [filters].
  List<int> endpoints(Map<String, String> filters) {
    final all = items('api');
    final method = filters['method']?.toUpperCase();
    final prefix = filters['pathPrefix'];
    final area = filters['area'];
    return [
      for (var i = 0; i < all.length; i++)
        if ((method == null || all[i]['v'] == method) &&
            (area == null || areaOf(all[i]) == area) &&
            (prefix == null || _hasPrefix(all[i]['u'], prefix)))
          i,
    ];
  }

  bool _hasPrefix(Object? url, String prefix) =>
      url is String &&
      (url.startsWith(prefix) || urlPath(url).startsWith(prefix));

  Iterable<Map<String, Object?>> _inArea(
    String key,
    Map<String, String> filters,
  ) {
    final area = filters['area'];
    return items(key).where((item) => area == null || areaOf(item) == area);
  }

  Iterable<Map<String, Object?>> _screens(Map<String, String> filters) {
    final prefix = filters['pathPrefix'];
    return _inArea('screens', filters).where(
      (item) =>
          prefix == null || (item['route'] as String? ?? '').startsWith(prefix),
    );
  }

  int _countFindings(Map<String, String> filters) {
    final severity = filters['severity'];
    final rule = filters['rule'];
    final area = filters['area'];
    return findings
        .where(
          (finding) =>
              (severity == null || finding.severity.name == severity) &&
              (rule == null || finding.rule == rule) &&
              (area == null ||
                  finding.evidence.any((e) => fileAreas[e.file] == area)),
        )
        .length;
  }
}
