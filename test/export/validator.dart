/// Structural rules of OpenAPI 3.1 that the exporter must keep.
library;

const _methods = {
  'get', 'put', 'post', 'delete', 'options', 'head', 'patch', 'trace', //
};

/// Every broken rule in [document], empty when there is none.
List<String> openApiProblems(Map<String, Object?> document) {
  final problems = <String>[];
  if (!'${document['openapi']}'.startsWith('3.1.')) problems.add('openapi');
  final info = document['info'];
  if (info is! Map || info['title'] is! String || info['version'] is! String) {
    problems.add('info needs a title and a version');
  }
  final paths = document['paths'];
  if (paths is! Map) return [...problems, 'paths is missing'];
  final components = document['components'] as Map? ?? {};
  final schemas = components['schemas'] as Map? ?? {};
  for (final name in schemas.keys) {
    if (!RegExp(r'^[A-Za-z0-9._\-]+$').hasMatch('$name')) {
      problems.add('schema name $name');
    }
  }
  final shapes = <String>{};
  final ids = <String>{};
  for (final entry in paths.entries) {
    final template = '${entry.key}';
    final item = entry.value as Map;
    if (!template.startsWith('/')) problems.add('$template: no leading /');
    if (template.contains(RegExp('[?#]'))) problems.add('$template: query');
    final names = [
      for (final m in RegExp(r'\{([^{}/]*)\}').allMatches(template)) m[1]!,
    ];
    if (template
        .replaceAll(RegExp(r'\{[^{}/]+\}'), '')
        .contains(RegExp('[{}]'))) {
      problems.add('$template: bad braces');
    }
    if (names.toSet().length != names.length) {
      problems.add('$template: repeated parameter');
    }
    if (!shapes.add(template.replaceAll(RegExp(r'\{[^}]*\}'), '{}'))) {
      problems.add('$template: same template twice');
    }
    final shared = item['parameters'] as List? ?? const [];
    for (final method in item.keys.where(_methods.contains)) {
      final operation = item[method] as Map;
      final at = '$method $template';
      if (!ids.add('${operation['operationId']}')) {
        problems.add('$at: operationId repeated');
      }
      final parameters = [
        ...shared,
        ...operation['parameters'] as List? ?? const [],
      ].cast<Map>();
      final keys = <String>{};
      for (final parameter in parameters) {
        if (!keys.add('${parameter['in']} ${parameter['name']}')) {
          problems.add('$at: parameter ${parameter['name']} twice');
        }
        if (parameter['schema'] is! Map) problems.add('$at: no schema');
        if (parameter['in'] == 'path' && parameter['required'] != true) {
          problems.add('$at: path parameter not required');
        }
      }
      final declared = {
        for (final p in parameters)
          if (p['in'] == 'path') '${p['name']}',
      };
      if (declared.length != names.length || !declared.containsAll(names)) {
        problems.add('$at: declared $declared, template has $names');
      }
      final responses = operation['responses'];
      if (responses is! Map || responses.isEmpty) {
        problems.add('$at: no responses');
      } else {
        for (final r in responses.entries) {
          if (!RegExp(r'^(default|[1-5]\d\d)$').hasMatch('${r.key}')) {
            problems.add('$at: response key ${r.key}');
          }
          if ((r.value as Map)['description'] is! String) {
            problems.add('$at: response without description');
          }
        }
      }
      final body = operation['requestBody'];
      if (body is Map && (body['content'] as Map? ?? {}).isEmpty) {
        problems.add('$at: requestBody without content');
      }
      if ((operation['x-evidence'] as List? ?? []).isEmpty) {
        problems.add('$at: no evidence');
      }
    }
  }
  void refs(Object? value) {
    if (value is Map) {
      final ref = value[r'$ref'];
      if (ref is String && !schemas.containsKey(ref.split('/').last)) {
        problems.add('dangling $ref');
      }
      value.values.forEach(refs);
    } else if (value is List) {
      value.forEach(refs);
    }
  }

  refs(document);
  return problems;
}
