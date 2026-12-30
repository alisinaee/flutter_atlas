import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_mcp/client.dart';
import 'package:dart_mcp/stdio.dart';
import 'package:flutter_atlas/flutter_atlas.dart';
import 'package:flutter_atlas/src/diff/baseline.dart';
import 'package:flutter_atlas/src/mcp/atlas_index.dart';
import 'package:flutter_atlas/src/mcp/layer_stamp.dart';
import 'package:flutter_atlas/src/mcp/mcp_server.dart';
import 'package:test/test.dart';

import '../project/fixture.dart';

final class _Client extends MCPClient {
  _Client() : super(Implementation(name: 'test_client', version: '1.0.0'));
}

const _api =
    '''
class Gateway {
  void send(String path) {}
}

class Repo {
  final Gateway gateway = Gateway();
  void load() {
    gateway.send('/v1/things');
  }

  void login() {
    signIn('${'x'}', 'padding padding padding padding padding padding padding', password: 'SUPERSECRETVALUE1234567890');
  }
}
''';

const _enrich = {
  'id': 'CartScreen',
  'action': 'enrich',
  'description': 'Pays the cart.',
  'reason': 'not visible in the code',
};

void main() {
  late Project project;
  late ServerConnection connection;
  late Atlas current;

  Atlas atlas({List<Finding> findings = const []}) => buildAtlas(
    findings: findings,
    extra: {
      'api': [
        {
          'v': 'POST',
          'u': '/v1/orders',
          'f': cartFile,
          'l': 4,
          'req': 'Order',
          'res': 'List<Order>?',
        },
      ],
      'models': [
        {
          'n': 'Order',
          'f': cartFile,
          'l': 7,
          'fl': [
            ['id', 'String'],
            ['total', 'int'],
            ['local', 'bool'],
            ['odd', 'String'],
          ],
          'jn': [
            ['total', 'total_cents'],
            ['local', false],
            ['odd', null],
          ],
        },
      ],
    },
  );

  Future<CallToolResult> call(String name, [Map<String, Object?>? arguments]) =>
      connection.callTool(CallToolRequest(name: name, arguments: arguments));

  Future<Map<String, Object?>> ok(
    String name, [
    Map<String, Object?>? arguments,
  ]) async {
    final result = await call(name, arguments);
    final text = (result.content.single as TextContent).text;
    expect(result.isError, isNot(true), reason: text);
    expect(text.length, lessThanOrEqualTo(20000));
    return jsonDecode(text) as Map<String, Object?>;
  }

  Future<String> error(String name, Map<String, Object?> arguments) async {
    final result = await call(name, arguments);
    expect(result.isError, isTrue, reason: '$name $arguments');
    return (result.content.single as TextContent).text;
  }

  Map<String, Object?> screenOverride() => {
    ..._enrich,
    'evidence': evidence(1),
  };

  setUp(() async {
    project = Project()..write('lib/api.dart', _api);
    current = atlas();
    final toServer = StreamController<List<int>>();
    final toClient = StreamController<List<int>>();
    final server = FlutterAtlasMcpServer(
      stdioChannel(input: toServer.stream, output: toClient.sink),
      projectRoot: project.root,
      load: () => current,
      rescan: () async => current = atlas(),
    );
    final client = _Client();
    connection = client.connectServer(
      stdioChannel(input: toClient.stream, output: toServer.sink),
    );
    await connection.initialize(
      InitializeRequest(
        protocolVersion: ProtocolVersion.latestSupported,
        capabilities: client.capabilities,
        clientInfo: client.implementation,
      ),
    );
    connection.notifyInitialized(InitializedNotification());
    await server.initialized;
    addTearDown(() async {
      await client.shutdown();
      await server.shutdown();
    });
  });

  group('the layer on a running server', () {
    test('an override added later is seen by the next call', () async {
      expect(await ok('overview'), isNot(contains('projectLayer')));

      project.overrides({
        'screens': [screenOverride()],
        'edges': [
          {
            'action': 'resolve',
            'from': 'CartScreen',
            'to': 'CheckoutScreen',
            'evidence': evidence(3),
            'reason': 'always checkout',
          },
        ],
      });

      final overview = await ok('overview');
      expect(overview['projectLayer'], {
        'applied': 2,
        'stale': 0,
        'invalid': 0,
        'suppressed': 0,
        'problems': 0,
      });
      expect((overview['coverage']! as Map)['routes'], {
        'resolved': 0,
        'total': 1,
        'byOverride': 1,
      });
      final screen = await ok('get_item', {
        'kind': 'screens',
        'id': 'CartScreen',
      });
      expect(screen['item'], containsPair('description', 'Pays the cart.'));
      expect(
        screen['item'],
        containsPair('source', 'Project override · lib/cart.dart:1'),
      );
      expect(
        screen['item'],
        containsPair('overrideReason', 'not visible in the code'),
      );
      final graph = await ok('navigation_graph');
      expect(jsonEncode(graph), contains('Project override · lib/cart.dart:3'));
      expect((await ok('list_gaps'))['totalUnresolved'], 0);

      File(project.path('flutter_atlas/overrides.json')).deleteSync();
      expect(await ok('overview'), isNot(contains('projectLayer')));
      expect((await ok('list_gaps'))['totalUnresolved'], 1);
    });

    test('notices an edit of the same size and a changed source', () async {
      project.overrides({
        'screens': [screenOverride()],
      });
      Future<String> description() async => jsonEncode(
        await ok('get_item', {'kind': 'screens', 'id': 'CartScreen'}),
      );
      expect(await description(), contains('Pays the cart.'));

      project.overrides({
        'screens': [
          {...screenOverride(), 'description': 'Pays the bill.'},
        ],
      });
      expect(await description(), contains('Pays the bill.'));

      project.write(cartFile, '// moved on\nclass Gone {}\n');
      expect((await ok('overview'))['projectLayer'], containsPair('stale', 1));
    });

    test('keeps the layer after a rescan and writes none of it', () async {
      project.overrides({
        'screens': [screenOverride()],
      });
      final file = File(project.path('flutter_atlas/overrides.json'));
      final before = file.readAsStringSync();
      await ok('overview');
      final rescanned = await ok('rescan');
      expect(rescanned['projectLayer'], containsPair('applied', 1));
      await ok('validate_project_layer');
      expect(file.readAsStringSync(), before);
      expect(Directory(project.path('flutter_atlas')).listSync(), hasLength(1));
    });

    test('an override does not make another file readable', () async {
      project.write('notes.txt', 'not part of the map\n');
      project.overrides({
        'edges': [
          {
            'action': 'add',
            'from': 'CartScreen',
            'to': 'CheckoutScreen',
            'evidence': {
              'file': 'notes.txt',
              'line': 1,
              'text': 'not part of the map',
            },
            'reason': 'why',
          },
        ],
      });
      expect(
        (await ok('overview'))['projectLayer'],
        containsPair('applied', 1),
      );
      expect(
        await error('get_evidence', {'file': 'notes.txt', 'line': 1}),
        contains('not in the scanned map'),
      );
    });
  });

  group('findings', () {
    final old = finding('empty-handler', 'Old');
    final fresh = finding('route-not-registered', 'Fresh');

    Future<void> withFindings(List<Finding> findings) async {
      current = atlas(findings: findings);
    }

    test('suppressed ones are left out and counted', () async {
      await withFindings([old, fresh]);
      project.overrides({
        'suppressions': [
          {'id': 'route-not-registered|$cartFile|Fresh', 'reason': 'remote'},
        ],
      });
      final listed = await ok('list_items', {'kind': 'findings'});
      expect(listed['totalMatched'], 1);
      expect(listed['suppressed'], 1);
      expect(jsonEncode(listed['items']), isNot(contains('Fresh')));
      final counts = (await ok('overview'))['counts']! as Map;
      expect(counts['findings'], 1);
    });

    test('newSinceBaseline lists what the baseline lacks', () async {
      await withFindings([old, fresh]);
      const args = {'kind': 'findings', 'newSinceBaseline': true};
      expect(
        await error('list_items', args),
        contains('flutter_atlas check --write-baseline'),
      );
      project.write(defaultBaselineName, 'nonsense');
      expect(await error('list_items', args), contains('cannot be read'));

      Baseline.of([old]).save(project.path(defaultBaselineName));
      final listed = await ok('list_items', args);
      expect(listed['totalMatched'], 1);
      expect(listed['baseline'], defaultBaselineName);
      expect(jsonEncode(listed['items']), contains('Fresh'));
      expect(
        await error('list_items', {'kind': 'api', 'newSinceBaseline': true}),
        contains('only applies'),
      );
    });
  });

  test('trace_links shows the fields of request and response', () async {
    final trace = await ok('trace_links', {
      'target': 'POST /v1/orders',
      'kind': 'api',
    });
    final link = (trace['links']! as List).first as Map;
    for (final side in ['request', 'response']) {
      expect(link[side], {
        'model': 'Order',
        'file': cartFile,
        'line': 7,
        'fields': [
          {'name': 'id', 'type': 'String'},
          {'name': 'total', 'type': 'int', 'jsonName': 'total_cents'},
          {'name': 'local', 'type': 'bool', 'inJson': false},
          {'name': 'odd', 'type': 'String', 'jsonNameUnknown': true},
        ],
      });
    }
  });

  group('explain_line', () {
    test('uses the adapters of the configuration, read on each call', () async {
      const at = {'file': 'lib/api.dart', 'line': 8};
      Map<String, Object?> sent(Map<String, Object?> result) =>
          (result['calls']! as List).first as Map<String, Object?>;

      expect(sent(await ok('explain_line', at)), isNot(contains('adapter')));
      project.write(
        'flutter_atlas.yaml',
        'api_clients:\n  - call: Gateway.send\n    path_arg: 0\n'
            '    method: GET\n',
      );
      final result = await ok('explain_line', at);
      expect(sent(result), containsPair('adapter', 'Gateway.send'));
      expect(sent(result), containsPair('category', 'api'));
      expect(result['truncated'], isFalse);
      expect(result['stale'], isFalse);
    });

    test('redacts a secret that shortening would cut in half', () async {
      final result = await ok('explain_line', {
        'file': 'lib/api.dart',
        'line': 12,
      });
      expect(jsonEncode(result), contains('REDACTED'));
      expect(jsonEncode(result), isNot(contains('SUPER')));
    });

    test('refuses paths outside, absolute paths and links', () async {
      final outside = Directory.systemTemp.createTempSync('atlas_outside_');
      addTearDown(() => outside.deleteSync(recursive: true));
      File('${outside.path}/x.dart').writeAsStringSync('void x() {}\n');
      Link(project.path('lib/out.dart')).createSync('${outside.path}/x.dart');
      Link(project.path('lib/in.dart')).createSync(project.path(cartFile));
      Link(project.path('lib/dir')).createSync(outside.path);
      project.write('lib/.env', 'A=1');

      for (final file in [
        '../x.dart',
        'lib/../../x.dart',
        '/etc/passwd',
        project.path(cartFile),
        r'C:\x.dart',
        'lib/out.dart',
        'lib/in.dart',
        'lib/dir/x.dart',
        'lib/.env',
        'lib/none.dart',
        'pubspec.yaml',
        '',
      ]) {
        await error('explain_line', {'file': file, 'line': 1});
      }
      expect(
        await error('explain_line', {'file': cartFile, 'line': 99}),
        contains('lines 1 to'),
      );
    });

    test('a broken configuration is a tool error', () async {
      project.write('flutter_atlas.yaml', 'a: [');
      expect(
        await error('explain_line', {'file': cartFile, 'line': 1}),
        contains('not valid YAML'),
      );
    });
  });

  group('validate_project_layer', () {
    test('is clean without a layer', () async {
      expect(await ok('validate_project_layer'), {
        'ok': true,
        'errors': 0,
        'warnings': 0,
        'problems': <Object?>[],
        'truncated': false,
        'stale': false,
      });
    });

    test('lists override, configuration and YAML problems', () async {
      project.overrides({
        'screens': [
          {...screenOverride(), 'id': 'NoScreen'},
        ],
      });
      project.write('flutter_atlas.yaml', 'colour: red\n');
      var result = await ok('validate_project_layer');
      expect(result['ok'], isFalse);
      expect(result['errors'], 1);
      expect(result['warnings'], 1);
      expect(jsonEncode(result), contains('NoScreen'));
      expect(jsonEncode(result), contains('colour'));

      project.write('flutter_atlas.yaml', 'a: [');
      result = await ok('validate_project_layer');
      expect(result['errors'], 2);
    });

    test('checks panel tabs and import limits like the CLI', () async {
      project.write(
        'flutter_atlas.yaml',
        'panel: {landing: nowhere}\n'
            'deny_imports:\n  - {from: domian, to: data}\n',
      );
      final result = jsonEncode(await ok('validate_project_layer'));
      expect(result, contains('nowhere'));
      expect(result, contains('domian'));
    });

    test('stays within the response limit', () async {
      project.overrides({
        'suppressions': [
          for (var i = 0; i < 400; i++)
            {'id': 'none|$cartFile|$i', 'reason': 'why'},
        ],
      });
      final result = await ok('validate_project_layer');
      expect(result['warnings'], 400);
      expect(result['truncated'], isTrue);
      expect(result['problems'], isNotEmpty);
    });
  });

  group('security on evidence stamps', () {
    test('sourceStamp and AtlasIndex ignore escaping and symlinked paths', () {
      final outside = Directory.systemTemp.createTempSync('atlas_outside_');
      addTearDown(() => outside.deleteSync(recursive: true));
      final secretFile = File('${outside.path}/secret.dart')
        ..writeAsStringSync('final secret = true;\n');
      final linkPath = project.path('lib/link_out.dart');
      try {
        Link(linkPath).createSync(secretFile.path);
      } on FileSystemException {
        return; // Symlinks may require elevated rights on Windows.
      }

      final stamp = sourceStamp(project.root, [
        secretFile.path,
        '../outside.dart',
        'lib/link_out.dart',
        'lib/api.dart',
      ]);
      expect(stamp, contains('lib/api.dart='));
      expect(stamp, isNot(contains('secret.dart')));
      expect(stamp, isNot(contains('outside.dart')));
      expect(stamp, isNot(contains('link_out.dart')));

      project.overrides({
        'screens': [
          {
            ..._enrich,
            'evidence': {'file': secretFile.path, 'line': 1},
          },
          {
            ..._enrich,
            'evidence': {'file': '../outside.dart', 'line': 1},
          },
          {
            ..._enrich,
            'evidence': {'file': 'lib/link_out.dart', 'line': 1},
          },
          screenOverride(),
        ],
      });
      final index = AtlasIndex(atlas: current, projectRoot: project.root);
      expect(index.evidenceFiles, {cartFile});
    });
  });
}
