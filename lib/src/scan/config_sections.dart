/// Reads the structured sections of `flutter_atlas.yaml`. A value that cannot
/// be used adds a warning and is ignored.
library;

import '../atlas.dart' show Severity;
import 'atlas_config.dart';

/// The keys that configure adapters.
const Set<String> adapterKeys = {
  'nav_helpers',
  'api_clients',
  'state_bases',
  'storage_clients',
};

/// Reads the four adapter lists.
ProjectAdapters readAdapters(
  Map<Object?, Object?> document,
  List<String> warnings,
) {
  List<T> read<T>(
    String key,
    Set<String> fields,
    T? Function(_Entry entry) parse,
  ) => _entries(key, document[key], fields, warnings, parse);

  return ProjectAdapters(
    navigation: read('nav_helpers', const {
      'call',
      'target_arg',
      'route_kind',
    }, _navAdapter),
    api: read('api_clients', const {
      'call',
      'path_arg',
      'method',
      'method_arg',
      'body_arg',
      'query_arg',
    }, _apiAdapter),
    states: read('state_bases', const {'base', 'kind'}, _stateAdapter),
    storage: read('storage_clients', const {
      'call',
      'op',
      'key_arg',
    }, _storageAdapter),
  );
}

/// Reads `deny_imports`.
List<DenyImport> readDenyImports(Object? value, List<String> warnings) =>
    _entries(
      'deny_imports',
      value,
      const {'from', 'to', 'reason', 'severity'},
      warnings,
      (entry) {
        final from = entry.text('from');
        final to = entry.text('to');
        if (from == null || to == null) return null;
        return DenyImport(
          from: from,
          to: to,
          reason: entry.optionalText('reason') ?? '',
          severity: _severity(entry),
        );
      },
    );

/// Reads `max_import_cycles`.
int? readMaxImportCycles(Object? value, List<String> warnings) {
  if (value == null || value is int && value >= 0) return value as int?;
  warnings.add(
    '"max_import_cycles" must be a whole number of 0 or more; ignored.',
  );
  return null;
}

/// Reads `min_translation_coverage`, a percentage.
num? readMinTranslationCoverage(Object? value, List<String> warnings) {
  if (value == null || value is num && value >= 0 && value <= 100) {
    return value as num?;
  }
  warnings.add(
    '"min_translation_coverage" must be a number from 0 to 100; ignored.',
  );
  return null;
}

/// Reads `panel`.
PanelSettings readPanel(Object? value, List<String> warnings) {
  if (value == null) return const PanelSettings();
  if (value is! Map) {
    warnings.add('"panel" must be a map; ignored.');
    return const PanelSettings();
  }
  final entry = _Entry('panel', value, warnings);
  entry.checkFields(const {'landing', 'hidden_tabs', 'order'});
  final hidden = entry.texts('hidden_tabs');
  // What is missing must stay visible.
  if (hidden.contains('coverage')) {
    warnings.add('"coverage" cannot be hidden; ignored in "panel".');
  }
  return PanelSettings(
    landing: entry.optionalText('landing'),
    hiddenTabs: [
      for (final tab in hidden)
        if (tab != 'coverage') tab,
    ],
    order: entry.texts('order'),
  );
}

List<T> _entries<T>(
  String key,
  Object? value,
  Set<String> fields,
  List<String> warnings,
  T? Function(_Entry entry) parse,
) {
  if (value == null) return [];
  if (value is! List) {
    warnings.add('"$key" must be a list; ignored.');
    return [];
  }
  final result = <T>[];
  for (var i = 0; i < value.length; i++) {
    final item = value[i];
    final where = '$key[$i]';
    if (item is! Map) {
      warnings.add('"$where" must be a map of keys; ignored.');
      continue;
    }
    final entry = _Entry(where, item, warnings)..checkFields(fields);
    final parsed = parse(entry);
    if (parsed != null) result.add(parsed);
  }
  return result;
}

/// One map of the file, and how to complain about it.
class _Entry {
  _Entry(this.where, this.values, this.warnings);

  final String where;
  final Map<Object?, Object?> values;
  final List<String> warnings;

  void warn(String problem) => warnings.add('"$where": $problem; ignored.');

  void checkFields(Set<String> fields) {
    for (final key in values.keys) {
      if (!fields.contains(key)) warn('unknown key "$key"');
    }
  }

  /// A required text.
  String? text(String key) {
    if (values[key] != null) return optionalText(key);
    warn('"$key" is missing');
    return null;
  }

  String? optionalText(String key) {
    final value = values[key];
    if (value == null) return null;
    if (value is String && value.trim().isNotEmpty) return value.trim();
    warn('"$key" must be text');
    return null;
  }

  List<String> texts(String key) {
    final value = values[key];
    if (value == null) return const [];
    if (value is List && value.every((v) => v is String)) {
      return value.cast<String>().toList();
    }
    warn('"$key" must be a list of names');
    return const [];
  }

  CallName? callName() {
    final written = text('call');
    if (written == null) return null;
    final name = CallName.parse(written);
    if (name == null) warn('"call" must be Type.member or a function name');
    return name;
  }

  ArgRef? argument(String key) {
    final value = values[key];
    if (value == null) return null;
    if (value is int && value >= 0) return ArgRef.position(value);
    if (value is String && RegExp(r'^[A-Za-z_$][\w$]*$').hasMatch(value)) {
      return ArgRef.named(value);
    }
    warn('"$key" must be a position (0, 1, ..) or an argument name');
    return null;
  }

  ArgRef? requiredArgument(String key) {
    if (values[key] == null) warn('"$key" is missing');
    return argument(key);
  }

  /// The value of [key] when it is one of [allowed].
  String? choice(String key, List<String> allowed, {String? orElse}) {
    final value = values[key] ?? orElse;
    if (allowed.contains(value)) return value as String?;
    warn('"$key" must be one of ${allowed.join(', ')}');
    return null;
  }
}

NavAdapter? _navAdapter(_Entry entry) {
  final call = entry.callName();
  final target = entry.requiredArgument('target_arg');
  final kind = entry.choice(
    'route_kind',
    NavAdapter.routeKinds,
    orElse: 'push',
  );
  if (call == null || target == null || kind == null) return null;
  return NavAdapter(call: call, target: target, routeKind: kind);
}

ApiAdapter? _apiAdapter(_Entry entry) {
  final call = entry.callName();
  final path = entry.requiredArgument('path_arg');
  final method = entry.values['method'];
  final methodArg = entry.argument('method_arg');
  final verb = method == null ? null : '$method'.toUpperCase();
  if (method != null && entry.values['method_arg'] != null) {
    entry.warn('give "method" or "method_arg", not both');
    return null;
  }
  if (verb != null && !ApiAdapter.methods.contains(verb)) {
    entry.warn('"method" must be one of ${ApiAdapter.methods.join(', ')}');
    return null;
  }
  if (method == null && entry.values['method_arg'] == null) {
    entry.warn('"method" or "method_arg" is missing');
    return null;
  }
  if (call == null || path == null || verb == null && methodArg == null) {
    return null;
  }
  return ApiAdapter(
    call: call,
    path: path,
    method: verb,
    methodArg: methodArg,
    body: entry.argument('body_arg'),
    query: entry.argument('query_arg'),
  );
}

StateAdapter? _stateAdapter(_Entry entry) {
  final base = entry.text('base');
  final kind = entry.text('kind');
  if (base == null || kind == null) return null;
  return StateAdapter(base: base, kind: kind);
}

StorageAdapter? _storageAdapter(_Entry entry) {
  final call = entry.callName();
  final op = entry.choice('op', StorageAdapter.operations);
  if (call == null || op == null) return null;
  return StorageAdapter(call: call, op: op, key: entry.argument('key_arg'));
}

Severity? _severity(_Entry entry) {
  if (entry.values['severity'] == null) return null;
  final name = entry.choice('severity', [
    for (final severity in Severity.values) severity.name,
  ]);
  return name == null ? null : Severity.values.byName(name);
}
