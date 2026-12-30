import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/cli/cli_context.dart';
import 'package:flutter_atlas/src/cli/cli_runner.dart';
import 'package:flutter_atlas/src/export/openapi_exporter.dart';
import 'package:flutter_atlas/src/export/openapi_url.dart';
import 'package:test/test.dart';

import '../scan/fixture.dart';
import 'validator.dart';

Map<String, Object?> _call(
  String verb,
  String url, {
  int line = 1,
  Map<String, Object?> more = const {},
}) => {
  'v': verb,
  'u': url,
  'c': 'Api',
  'm': 'load',
  'f': 'lib/api.dart',
  'l': line,
  ...more,
};

Atlas _atlas(
  List<Map<String, Object?>> api, {
  List<Map<String, Object?>> models = const [],
}) => Atlas(
  meta: AtlasMeta(
    name: 'tiny',
    package: 'tiny',
    generatedAt: DateTime.utc(2026),
    toolVersion: '0',
  ),
  map: {'api': api, 'models': models},
  code: const {},
  findings: const [],
);

/// Exports and checks the structural rules on the way.
Map<String, Object?> _export(
  List<Map<String, Object?>> api, {
  List<Map<String, Object?>> models = const [],
}) {
  final document =
      jsonDecode(jsonEncode(openApiDocument(_atlas(api, models: models))))
          as Map<String, Object?>;
  expect(openApiProblems(document), isEmpty);
  return document;
}

Map<String, Object?> _paths(Map<String, Object?> document) =>
    document['paths']! as Map<String, Object?>;

dynamic _operation(Map<String, Object?> document, String path, String method) =>
    (_paths(document)[path]! as Map)[method];

void main() {
  test('says these are the calls the app makes', () {
    final info = _export(const [])['info']! as Map;
    expect(info['description'], contains('calls the app makes'));
    expect(info['description'], contains('not the contract'));
  });

  test('turns interpolations into declared path parameters', () {
    final document = _export([
      _call('GET', 'https://a.dev/users/{widget.user.id}/posts/{id}'),
    ]);
    expect(_paths(document).keys.single, '/users/{userId}/posts/{id}');
    final operation = _operation(document, '/users/{userId}/posts/{id}', 'get');
    expect(operation['servers'], [
      {'url': 'https://a.dev'},
    ]);
    expect(operation['x-evidence'], [
      {'file': 'lib/api.dart', 'line': 1, 'class': 'Api', 'method': 'load'},
    ]);
  });

  test('merges the same path and method, and equivalent templates', () {
    final document = _export([
      _call('GET', '/item/{id}', line: 3),
      _call('GET', '/item/{itemId}', line: 9),
      _call('DELETE', 'item/{other}', line: 12),
    ]);
    expect(_paths(document).keys, ['/item/{id}']);
    final operation = _operation(document, '/item/{id}', 'get');
    expect((operation['x-evidence'] as List).map((e) => e['line']), [3, 9]);
    expect(_operation(document, '/item/{id}', 'delete'), isNotNull);
  });

  test('keeps operation ids unique', () {
    final document = _export([_call('GET', '/a-b'), _call('GET', '/a/b')]);
    expect(
      [
        for (final path in _paths(document).values)
          ((path! as Map)['get'] as Map)['operationId'],
      ],
      ['get_a_b', 'get_a_b_2'],
    );
  });

  test('lists what it cannot resolve instead of inventing it', () {
    final document = _export([
      _call('GET', '{url}', line: 1),
      _call('GET', 'https://a.dev/{url}', line: 2),
      _call('GET', '{base}{key.url}', line: 3),
      _call('HTTP', '/known', line: 4),
      _call('GET', '/x/{List.generate(', line: 5),
      _call('WS', 'ws://a.dev/socket', line: 6),
    ]);
    expect(_paths(document), isEmpty);
    final unresolved = document['x-unresolved']! as List;
    expect(unresolved, hasLength(5));
    expect(unresolved.first['address'], '{url}');
    expect(unresolved.first['x-evidence'][0]['line'], 1);
    expect((document['x-non-http']! as List).single['method'], 'WS');
  });

  test('never copies query values, and redacts secrets', () {
    final document = _export([
      _call(
        'GET',
        'https://me:hunter22@a.dev/w?apiKey=2b557cc4&q={a?.b ?? c}',
        more: {
          'qp': {'apiKey': '2b557cc4', 'lat': '{lat}'},
          'hdr': {'X-Api-Key': 'zzz', 'Authorization': 'Bearer abc', 'kKey': 1},
        },
      ),
      _call('GET', '{url}?token=abcdef', line: 2),
    ]);
    final text = jsonEncode(document);
    for (final secret in ['2b557cc4', 'hunter22', 'abcdef', 'zzz', 'abc"']) {
      expect(text, isNot(contains(secret)));
    }
    final operation = _operation(document, '/w', 'get');
    expect(
      (operation['parameters'] as List).map((p) => '${p['in']} ${p['name']}'),
      ['query apiKey', 'query q', 'query lat', 'header X-Api-Key'],
    );
    expect(operation['x-header-expressions'], contains('kKey'));
  });

  test('makes models schemas and leaves unknown types empty', () {
    final document = _export(
      [
        _call(
          'POST',
          '/users',
          more: {
            'req': 'NewUser?',
            'res': 'User',
            'ret': 'Future<Either<Failure, List<User>>>',
            'st': ['r.statusCode == 201', 'r.statusCode >= 400'],
          },
        ),
        _call('GET', '/odd', more: {'res': 'Widget', 'ret': 'Future<Widget>'}),
        _call('GET', '/list', more: {'res': 'User'}),
        _call(
          'PUT',
          '/raw',
          more: {
            'bk': ['name'],
            'req': 'Missing',
          },
        ),
      ],
      models: [
        {
          'n': 'User',
          'f': 'lib/user.dart',
          'l': 4,
          'fl': [
            ['id', 'int'],
            ['born', 'DateTime?'],
            ['friends', 'List<User>'],
          ],
        },
        {'n': 'NewUser', 'f': 'lib/user.dart', 'l': 20, 'fl': <Object?>[]},
        {'n': 'Twin', 'f': 'lib/a.dart', 'l': 1, 'fl': <Object?>[]},
        {'n': 'Twin', 'f': 'lib/b.dart', 'l': 1, 'fl': <Object?>[]},
      ],
    );
    final schemas = (document['components']! as Map)['schemas'] as Map;
    expect(schemas.keys, ['User', 'NewUser', 'Twin', 'Twin_2']);
    const user = {r'$ref': '#/components/schemas/User'};
    expect(schemas['User']['properties'], {
      'id': {'type': 'integer'},
      'born': {'x-dart-type': 'DateTime'},
      'friends': {'type': 'array', 'items': user},
    });
    expect(schemas['User']['x-evidence'], [
      {'file': 'lib/user.dart', 'line': 4},
    ]);
    final post = _operation(document, '/users', 'post');
    expect(post['requestBody']['content']['*/*']['schema']['anyOf'], [
      {r'$ref': '#/components/schemas/NewUser'},
      {'type': 'null'},
    ]);
    expect(post['responses'].keys, ['201']);
    expect(post['responses']['201']['content']['*/*']['schema'], {
      'type': 'array',
      'items': user,
    });
    final odd = _operation(document, '/odd', 'get');
    expect(odd['responses']['default']['content']['*/*']['schema'], {
      'x-dart-type': 'Widget',
    });
    // Without a return type, one user or many is not known.
    final list = _operation(document, '/list', 'get');
    expect(list['responses']['default']['content']['*/*']['schema'], {
      'x-dart-type': 'User',
    });
    final raw = _operation(document, '/raw', 'put');
    expect(raw['requestBody']['content']['*/*']['schema']['properties'], {
      'name': <String, Object?>{},
    });
  });

  test('reads server parts and parameter names', () {
    expect(parseAppUrl('{base}search').template(const []), '/search');
    expect(parseAppUrl('{base}search').serverExpression, '{base}');
    expect(
      parseAppUrl('https://{host}:{port}/v1').serverExpression,
      'https://{host}:{port}',
    );
    expect(parseAppUrl('https://a.dev').shape, '/');
    expect(parseAppUrl('{id}/comments').shape, '/{}/comments');
    expect(parameterName('Uri.encodeComponent(tag)'), 'tag');
    expect(parameterName('tournament.standing!.page'), 'page');
    expect(parameterName('max(0, a - b)'), 'param');
  });

  test('export writes the document from a scan or the saved map', () async {
    final fixture = Fixture({
      'pubspec.yaml': '${Fixture.pubspec}  http: ^1.0.0\n',
      'lib/main.dart':
          "import 'package:http/http.dart' as http;\n"
          'void main() => load(1);\n'
          'Future<void> load(int id) =>\n'
          "    http.get(Uri.parse('https://a.dev/items/\$id'));\n",
    });
    addTearDown(fixture.dispose);
    final out = StringBuffer();
    final err = StringBuffer();
    final context = CliContext(out: out, err: err);
    expect(await runCli(['export', fixture.root], context: context), 0);
    final scanned = jsonDecode('$out') as Map<String, Object?>;
    expect(openApiProblems(scanned), isEmpty);
    expect(_paths(scanned).keys, ['/items/{id}']);

    await runCli(['scan', fixture.root], context: context);
    fixture.write('lib/main.dart', 'void main() {}\n');
    final file = fixture.path('out/api.json');
    expect(
      await runCli([
        'export',
        fixture.root,
        '--format',
        'openapi',
        '--out',
        file,
      ], context: context),
      0,
    );
    expect('$err', contains('out of date'));
    expect(File(file).readAsStringSync(), contains('/items/{id}'));
  });
}
