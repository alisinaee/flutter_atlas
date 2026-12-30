import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/flutter_atlas.dart';
import 'package:flutter_atlas/src/project/project_layer.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const cartFile = 'lib/cart.dart';
const cartSource = '''
class CartScreen {
  void pay() {
    router.open(config.next);
    client.send(url, body);
  }
}
class CheckoutScreen {}
''';

/// A temporary project with one source file and a `flutter_atlas` folder.
class Project {
  Project() {
    root = Directory.systemTemp.createTempSync('atlas_layer_').path;
    addTearDown(() => Directory(root).deleteSync(recursive: true));
    write(cartFile, cartSource);
  }

  late final String root;

  String path(String relative) => p.join(root, relative);

  void write(String relative, String content) => File(path(relative))
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(content);

  void overrides(Map<String, Object?> sections) => write(
    'flutter_atlas/overrides.json',
    jsonEncode({'schema': 1, ...sections}),
  );

  void view(String id, List<Object?> blocks, [Map<String, Object?>? extra]) =>
      write(
        'flutter_atlas/views/$id.json',
        jsonEncode({
          'schema': 1,
          'id': id,
          'title': 'Title $id',
          'blocks': blocks,
          ...?extra,
        }),
      );

  ProjectView apply([Atlas? atlas]) => applyProjectLayer(
    atlas ?? buildAtlas(),
    ProjectLayer.load(root),
    projectRoot: root,
  );
}

Map<String, Object?> evidence(int line, [String? text]) => {
  'file': cartFile,
  'line': line,
  'text': text ?? cartSource.split('\n')[line - 1].trim(),
};

Finding finding(String rule, String title, [List<Evidence>? at]) => Finding(
  rule: rule,
  severity: Severity.risk,
  title: title,
  detail: title,
  evidence: at ?? const [Evidence(cartFile, 2)],
);

Atlas buildAtlas({
  Map<String, Object?> extra = const {},
  List<Finding> findings = const [],
}) => Atlas(
  meta: AtlasMeta(
    name: 'a',
    package: 'a',
    generatedAt: DateTime.utc(2026),
    toolVersion: '0',
  ),
  map: {
    'screens': [
      {'id': 'CartScreen', 'route': '/cart', 'f': cartFile, 'l': 1},
      {'id': 'CheckoutScreen', 'f': cartFile, 'l': 7},
    ],
    'unres': [
      {'w': 'CartScreen', 'f': cartFile, 'l': 3, 'x': 'config.next'},
    ],
    'api': [
      {'v': 'POST', 'f': cartFile, 'l': 4, 'c': 'CartScreen', 'm': 'pay'},
      {'v': 'GET', 'u': '{base}/v1/pay/cards', 'f': cartFile, 'l': 2},
    ],
    'store': [
      {'op': 'read', 'f': cartFile, 'l': 2},
    ],
    'models': [
      {'n': 'Order', 'f': cartFile, 'l': 1},
    ],
    'nmodel': 7,
    'cov': {
      'callbacks': 1,
      'files': [1, 1],
      'routes': [1, 0],
      'api': [2, 1],
      'trig': [0, 0],
    },
    ...extra,
  },
  code: {
    'files': [
      {'f': cartFile, 'a': 'cart'},
    ],
    'cls': [
      {'n': 'Receipt'},
    ],
  },
  findings: findings,
);
