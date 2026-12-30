/// Groups files into product features, wherever their folders put them.
///
/// `ui/loan/a.dart`, `controller/loan/b.dart`, `model/x/loan/c.dart` and
/// `service/loan_services.dart` all belong to the feature `loan`.
library;

import 'dart:math' as math;

/// Folders that describe a technical role, never a feature.
const Set<String> _roleFolders = {
  'src',
  'app',
  'feature',
  'features',
  'module',
  'modules',
  'screen',
  'screens',
  'page',
  'pages',
  'view',
  'views',
  'ui',
  'presentation',
  'model',
  'models',
  'entity',
  'entities',
  'dto',
  'dtos',
  'controller',
  'controllers',
  'bloc',
  'blocs',
  'cubit',
  'cubits',
  'provider',
  'providers',
  'notifier',
  'notifiers',
  'viewmodel',
  'viewmodels',
  'view_model',
  'view_models',
  'store',
  'stores',
  'logic',
  'service',
  'services',
  'repository',
  'repositories',
  'data',
  'domain',
  'usecase',
  'usecases',
  'use_cases',
  'datasource',
  'datasources',
  'data_source',
  'data_sources',
  'api',
  'apis',
  'request',
  'response',
  'requests',
  'responses',
  'widget',
  'widgets',
  'component',
  'components',
  'state',
  'states',
  'bindings',
  'binding',
  'interfaces',
};

/// Folders whose content serves the whole app.
const Set<String> _sharedFolders = {
  'core',
  'common',
  'commons',
  'shared',
  'util',
  'utils',
  'helper',
  'helpers',
  'constant',
  'constants',
  'theme',
  'themes',
  'config',
  'l10n',
  'generated',
  'gen',
  'extension',
  'extensions',
  'base',
  'other',
  'others',
};

final RegExp _roleSuffix = RegExp(
  r'_(?:screens?|pages?|views?|services?|features?|modules?|controllers?|'
  r'blocs?|cubits?|repository|repositories|repo|api|models?|data|entity)$',
);

/// Returns the feature of every file in [files].
///
/// [screenFiles] are the files that declare screens: only names that own a
/// screen attract files from elsewhere, so shared code stays shared.
Map<String, String> groupByFeature(
  Iterable<String> files,
  Set<String> screenFiles,
) {
  final paths = {for (final file in files) file: _namesInPath(file)};
  final wrappers = _wrapperFolders(files);
  for (final entry in paths.entries) {
    entry.value.removeWhere(wrappers.contains);
  }

  final split = _tooBroad(paths);
  final first = {
    for (final entry in paths.entries)
      entry.key: _ownName(entry.key, entry.value, split),
  };
  final features = {
    for (final file in screenFiles)
      if (first[file] case final String name when !_isShared(name)) name,
  };

  return {
    for (final entry in paths.entries)
      entry.key: _resolve(entry.key, entry.value, first[entry.key]!, features),
  };
}

/// Folder names of [file] that may name a feature, outermost first.
List<String> _namesInPath(String file) {
  final parts = file.split('/');
  final start = parts.first == 'lib' ? 1 : 0;
  return [
    for (final folder in parts.sublist(start, parts.length - 1))
      if (!_roleFolders.contains(folder)) _stripRole(folder),
  ];
}

String _stripRole(String name) {
  final stripped = name.replaceFirst(_roleSuffix, '');
  return stripped.isEmpty ? name : stripped;
}

bool _isShared(String name) => _sharedFolders.contains(name);

/// Top folders that only wrap an architecture: their own children are
/// `features/`, `modules/` and similar.
Set<String> _wrapperFolders(Iterable<String> files) {
  const holders = {'feature', 'features', 'module', 'modules'};
  final wrappers = <String>{};
  for (final file in files) {
    final parts = file.split('/');
    final start = parts.first == 'lib' ? 1 : 0;
    if (parts.length > start + 3 &&
        !_roleFolders.contains(parts[start]) &&
        holders.contains(parts[start + 1])) {
      wrappers.add(_stripRole(parts[start]));
    }
  }
  return wrappers;
}

/// Names that hold many separate features, such as one folder for every
/// server-driven process. Their next folder is used instead.
Set<String> _tooBroad(Map<String, List<String>> paths) {
  final size = <String, int>{};
  final children = <String, Map<String, int>>{};
  for (final names in paths.values) {
    if (names.isEmpty) continue;
    size.update(names.first, (n) => n + 1, ifAbsent: () => 1);
    if (names.length < 2) continue;
    children
        .putIfAbsent(names.first, () => {})
        .update(names[1], (n) => n + 1, ifAbsent: () => 1);
  }
  final limit = math.max(80, paths.length * 0.1);
  return {
    for (final entry in size.entries)
      if (entry.value > limit &&
          !_isShared(entry.key) &&
          (children[entry.key] ?? const <String, int>{}).values
                  .where((n) => n >= 5)
                  .length >=
              4)
        entry.key,
  };
}

/// The name a file gets from its own folders alone.
String _ownName(String file, List<String> names, Set<String> split) {
  if (names.isEmpty) return _folderName(file);
  if (split.contains(names.first) && names.length > 1 && !_isShared(names[1])) {
    return names[1];
  }
  return names.first;
}

/// Name of last resort for a file outside any feature folder.
String _folderName(String file) {
  final parts = file.split('/');
  final start = parts.first == 'lib' ? 1 : 0;
  final folders = parts
      .sublist(start, parts.length - 1)
      .where((folder) => folder != 'src' && folder != 'app');
  return folders.isEmpty ? 'app start' : folders.first;
}

String _resolve(
  String file,
  List<String> names,
  String own,
  Set<String> features,
) {
  if (features.contains(own)) return own;
  for (final name in names) {
    if (features.contains(name)) return name;
  }
  // `service/loan_services.dart`: only the file name says what it is for.
  if (names.isEmpty || _isShared(own)) {
    final stem = file.split('/').last.replaceFirst(RegExp(r'\.dart$'), '');
    final named = _longestPrefix(_stripRole(stem), features);
    if (named != null && named.contains('_')) return named;
    if (named != null && _stripRole(stem) == named) return named;
    return own;
  }
  // `model/loan/` next to `ui/loan_request/`: join when only one can be meant.
  final longer = features.where((name) => name.startsWith('${own}_')).toList();
  if (longer.length == 1) return longer.single;
  return own;
}

String? _longestPrefix(String stem, Set<String> features) {
  String? best;
  for (final name in features) {
    if (stem != name && !stem.startsWith('${name}_')) continue;
    if (best == null || name.length > best.length) best = name;
  }
  return best;
}
