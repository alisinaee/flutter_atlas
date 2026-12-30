/// The dependencies of a scanned project.
library;

import 'package:yaml/yaml.dart';

import 'bounded_files.dart';

/// Names under `dependencies` in `pubspec.yaml`; empty when it cannot be read.
Set<String> dependencyNames(String root) {
  final text = readProjectFile(root, 'pubspec.yaml');
  if (text == null) return const {};
  try {
    final yaml = loadYaml(text);
    final dependencies = yaml is Map ? yaml['dependencies'] : null;
    return dependencies is Map
        ? {for (final name in dependencies.keys) '$name'}
        : const {};
  } on YamlException {
    return const {};
  }
}
