import 'dart:convert';

import '../atlas.dart';
import 'finding_id.dart';

/// Differences within one category, such as screens or API calls.
class CategoryDiff {
  const CategoryDiff(this.category, this.added, this.removed, this.changed);

  final String category;
  final List<String> added;
  final List<String> removed;

  /// Items present in both maps with different facts.
  final List<String> changed;

  bool get isEmpty => added.isEmpty && removed.isEmpty && changed.isEmpty;

  Map<String, Object?> toJson() => {
    'added': added,
    'removed': removed,
    'changed': changed,
  };
}

/// Compares two scans. Line numbers are ignored, so moved code is not a change.
/// Only categories with differences are returned.
List<CategoryDiff> diffAtlases(Atlas before, Atlas after) {
  final oldItems = _itemsOf(before);
  final newItems = _itemsOf(after);
  return [
    for (final category in newItems.keys)
      _compare(category, oldItems[category]!, newItems[category]!),
  ].where((diff) => !diff.isEmpty).toList();
}

/// Plain text, or Markdown when [markdown] is set.
String formatDiff(List<CategoryDiff> diffs, {bool markdown = false}) {
  if (diffs.isEmpty) return 'No differences.';
  final out = StringBuffer();
  for (final diff in diffs) {
    out.writeln(markdown ? '## ${diff.category}\n' : '${diff.category}:');
    for (final (label, sign, items) in [
      ('added', '+', diff.added),
      ('removed', '-', diff.removed),
      ('changed', '~', diff.changed),
    ]) {
      for (final item in items) {
        out.writeln(markdown ? '- $label: ${_code(item)}' : '  $sign $item');
      }
    }
    out.writeln();
  }
  return out.toString().trimRight();
}

/// Wraps project text so it cannot add Markdown of its own.
String _code(String text) => '`${text.replaceAll('`', "'")}`';

CategoryDiff _compare(
  String category,
  Map<String, String> before,
  Map<String, String> after,
) {
  List<String> sorted(Iterable<String> keys) => keys.toList()..sort();
  return CategoryDiff(
    category,
    sorted(after.keys.where((key) => !before.containsKey(key))),
    sorted(before.keys.where((key) => !after.containsKey(key))),
    sorted(
      after.keys.where(
        (key) => before.containsKey(key) && before[key] != after[key],
      ),
    ),
  );
}

/// Each category as item name to a signature of its facts.
Map<String, Map<String, String>> _itemsOf(Atlas atlas) {
  final map = atlas.map;
  final screens = _maps(map['screens']);
  return {
    'Screens': _group(screens, (s) => '${s['id']}', ['kind', 'f']),
    'Routes': _group(
      screens.where((s) => s['route'] != null),
      (s) => '${s['route']}',
      ['id', 'arg'],
    ),
    'Navigation': _group(_maps(map['edges']), (e) => '${e['a']} -> ${e['b']}', [
      'if',
    ]),
    'API calls': _group(
      _maps(map['api']),
      (a) => '${a['v']} ${a['u'] ?? '(unresolved)'} (${a['c']}.${a['m']})',
      ['ret', 'bk', 'auth'],
    ),
    'State holders': _group(_maps(map['logic']), (l) => '${l['n']}', [
      'k',
      'states',
      'ev',
    ]),
    'Storage keys': _group(_maps(map['store']), (s) => '${s['k']}', [
      'on',
      'op',
    ]),
    'Permissions': _permissions(map['plat']),
    'Packages': _group(_maps(map['pk']), (k) => '${k['n']}', ['v', 'dev']),
    'Findings': _findings(atlas.findings),
  };
}

List<Map<Object?, Object?>> _maps(Object? value) => [
  if (value is List) ...value.whereType<Map<Object?, Object?>>(),
];

/// Groups entries with the same name; their facts become one sorted signature.
Map<String, String> _group(
  Iterable<Map<Object?, Object?>> entries,
  String Function(Map<Object?, Object?>) nameOf,
  List<String> facts,
) {
  final grouped = <String, Set<String>>{};
  for (final entry in entries) {
    grouped
        .putIfAbsent(nameOf(entry), () => {})
        .add(jsonEncode([for (final fact in facts) entry[fact]]));
  }
  return {
    for (final MapEntry(:key, :value) in grouped.entries)
      key: (value.toList()..sort()).join(),
  };
}

Map<String, String> _permissions(Object? platforms) {
  final result = <String, String>{};
  if (platforms is! Map) return result;
  for (final MapEntry(key: platform, value: details) in platforms.entries) {
    if (details is! Map) continue;
    for (final (field, label) in const [
      ('perm', 'permission'),
      ('dbg', 'debug permission'),
      ('ent', 'entitlement'),
    ]) {
      final values = details[field];
      if (values is! List) continue;
      for (final value in values) {
        final name = value is Map ? value['k'] : value;
        result['$platform $label $name'] = value is Map ? '${value['v']}' : '';
      }
    }
  }
  return result;
}

Map<String, String> _findings(List<Finding> findings) {
  final titles = <String, String>{};
  for (final finding in findings) {
    for (final MapEntry(key: id, value: count) in findingIds(finding).entries) {
      titles[id] = '$count';
    }
  }
  return {
    for (final MapEntry(key: id, value: count) in titles.entries)
      id.replaceAll('|', ' ').trim(): count,
  };
}
