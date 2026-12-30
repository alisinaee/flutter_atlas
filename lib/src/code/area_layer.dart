/// Infers architectural feature area and layer from file paths and IR kinds.
library;

const Set<String> _containerFolders = {
  'src',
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
  'app',
};

final RegExp _interfacePriorityRx = RegExp(
  r'^lib/(?:ui|screens|pages)/|/(?:view|views|ui)/|_(?:screen|view|page)\.dart$',
);
final RegExp _dataRx = RegExp(
  r'/(?:data|network|networking|db|database|api|apis|data_sources|datasources|repositories|repository|services|storage)/|repository|_service\.dart|_storage\.dart|_preferences\.dart|_(?:api|dao|datasource)\.dart',
);
final RegExp _blocFolderRx = RegExp(
  r'/(?:bloc|cubit|blocs|cubits|controllers|notifiers|providers|view_models|viewmodels)/',
);
final RegExp _interfaceSecondaryRx = RegExp(
  r'/(?:view|views|ui|screens)/|_(?:screen|view|page)\.dart$',
);
final RegExp _logicRx = RegExp(
  r'/(?:bloc|cubit|blocs|cubits|controllers|notifiers|providers|view_models|viewmodels)/|_controller\.dart|_logic\.dart|_notifier\.dart|_(?:view_?model|bloc|cubit|store)\.dart|_providers?\.dart',
);
final RegExp _interfaceFallbackRx = RegExp(
  r'/(?:view|views|ui|presentation|widgets|screens|pages|components)/',
);
final RegExp _domainFallbackRx = RegExp(r'/(?:model|models|entities|logic)/');

/// Infers the feature area name from a normalized forward-slash [filePath].
///
/// Container folders (`src`, `features`, `modules`, `screens`, `pages`, `view`,
/// `views`, `ui`, `presentation`, `model`, ...) are skipped, and the next
/// folder names the feature. Files directly under `lib/` (or with only
/// `src` above them) return `'app start'`; `lib/screens/a.dart` is `screens`.
String inferArea(String filePath) {
  final parts = filePath.split('/');
  if (parts.length <= 1) {
    return 'app start';
  }
  final start = parts.first == 'lib' ? 1 : 0;
  final dirs = parts.sublist(start, parts.length - 1);
  var index = 0;
  while (index < dirs.length && _containerFolders.contains(dirs[index])) {
    index++;
  }
  if (index >= dirs.length) {
    // Layer-first projects without feature folders, such as `lib/screens/a.dart`.
    final named = dirs.where((dir) => dir != 'src' && dir != 'app');
    return named.isEmpty ? 'app start' : named.last;
  }
  return dirs[index];
}

/// Infers the architectural layer (`interface`, `logic`, `domain`, `data`, or
/// `shared`) from [filePath] and IR class/state [kinds].
///
/// View/UI paths take precedence over file names.
String inferLayer(String filePath, Set<String> kinds) {
  if (_interfacePriorityRx.hasMatch(filePath)) {
    return 'interface';
  }
  if (_dataRx.hasMatch(filePath) && !filePath.contains('/domain/')) {
    return 'data';
  }
  if (filePath.contains('/domain/')) {
    return 'domain';
  }
  if (_blocFolderRx.hasMatch(filePath)) {
    return 'logic';
  }
  if (_interfaceSecondaryRx.hasMatch(filePath)) {
    return 'interface';
  }
  if (_logicRx.hasMatch(filePath) || kinds.contains('state')) {
    return 'logic';
  }
  if (_interfaceFallbackRx.hasMatch(filePath) || kinds.contains('widget')) {
    return 'interface';
  }
  if (_domainFallbackRx.hasMatch(filePath)) {
    return 'domain';
  }
  return 'shared';
}
