import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_mcp/client.dart';
import 'package:dart_mcp/stdio.dart';
import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/mcp/mcp_server.dart';
import 'package:flutter_atlas/src/mcp/staleness.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

final class _TestMcpClient extends MCPClient {
  _TestMcpClient()
    : super(Implementation(name: 'test_client', version: '1.0.0'));
}

Future<
  ({
    _TestMcpClient client,
    ServerConnection connection,
    FlutterAtlasMcpServer server,
    InitializeResult init,
  })
>
_startConnectedPair({
  required String projectRoot,
  required Atlas Function() load,
  required Future<Atlas> Function() rescan,
}) async {
  final clientToServer = StreamController<List<int>>();
  final serverToClient = StreamController<List<int>>();
  final server = FlutterAtlasMcpServer(
    stdioChannel(input: clientToServer.stream, output: serverToClient.sink),
    projectRoot: projectRoot,
    load: load,
    rescan: rescan,
  );
  final client = _TestMcpClient();
  final connection = client.connectServer(
    stdioChannel(input: serverToClient.stream, output: clientToServer.sink),
  );
  final init = await connection.initialize(
    InitializeRequest(
      protocolVersion: ProtocolVersion.latestSupported,
      capabilities: client.capabilities,
      clientInfo: client.implementation,
    ),
  );
  connection.notifyInitialized(InitializedNotification());
  await server.initialized;
  return (client: client, connection: connection, server: server, init: init);
}

Map<String, Object?> _decodeToolJson(CallToolResult result) {
  expect(result.isError, isNot(true));
  expect(result.content, hasLength(1));
  final first = result.content.first;
  expect(first.isText, isTrue);
  final text = (first as TextContent).text;
  expect(text.length, lessThanOrEqualTo(20000));
  return jsonDecode(text) as Map<String, Object?>;
}

void main() {
  group('FlutterAtlasMcpServer fixture round trips', () {
    late Directory tempRoot;
    late Directory outsideDir;
    late String projectRoot;
    late Atlas currentAtlas;
    late ServerConnection connection;
    late FlutterAtlasMcpServer server;
    late InitializeResult initResult;

    Atlas buildFixtureAtlas(String root) {
      String hashOf(String relPath) {
        final bytes = File(p.join(root, relPath)).readAsBytesSync();
        return sha256Hex(bytes);
      }

      return Atlas(
        meta: AtlasMeta(
          name: 'FixtureShop',
          package: 'fixture_shop',
          generatedAt: DateTime.utc(2026, 12, 29, 10, 0),
          toolVersion: '0.1.0',
          commit: 'abc123',
          dirty: false,
          fileHashes: <String, String>{
            'lib/main.dart': hashOf('lib/main.dart'),
            'lib/screens/home_screen.dart': hashOf(
              'lib/screens/home_screen.dart',
            ),
            'lib/screens/detail_screen.dart': hashOf(
              'lib/screens/detail_screen.dart',
            ),
            'lib/bloc/auth_bloc.dart': hashOf('lib/bloc/auth_bloc.dart'),
            'lib/data/auth_api.dart': hashOf('lib/data/auth_api.dart'),
          },
        ),
        map: <String, Object?>{
          'screens': <Map<String, Object?>>[
            <String, Object?>{
              'id': 'HomeScreen',
              'route': '/',
              'kind': 'screen',
              'f': 'lib/screens/home_screen.dart',
              'l': 10,
              'wire': <List<String>>[
                <String>['title', 'Home'],
                <String>['button', 'Sign\u202E In\x07'],
              ],
              'parts': <String>['PrimaryButton'],
              'logic': <String>['AuthBloc'],
              'api': <String>['POST /login'],
            },
            <String, Object?>{
              'id': 'DetailScreen',
              'route': '/detail',
              'kind': 'screen',
              'f': 'lib/screens/detail_screen.dart',
              'l': 12,
              'parts': <String>['InfoCard'],
            },
          ],
          'edges': <Map<String, Object?>>[
            <String, Object?>{
              'a': 'HomeScreen',
              'b': 'DetailScreen',
              'w': 'PrimaryButton',
              'how': 'pushNamed',
              'txt': 'Open Detail',
              'on': 'PrimaryButton.onTap',
              'f': 'lib/screens/home_screen.dart',
              'l': 25,
            },
          ],
          'unres': <Map<String, Object?>>[
            <String, Object?>{
              'w': 'HomeScreen',
              'x': 'Navigator.pushNamed(context, dynamicRoute)',
              'f': 'lib/screens/home_screen.dart',
              'l': 31,
            },
          ],
          'logic': <Map<String, Object?>>[
            <String, Object?>{
              'n': 'AuthBloc',
              'k': 'Bloc',
              'x': 'Bloc<AuthEvent, AuthState>',
              'f': 'lib/bloc/auth_bloc.dart',
              'l': 5,
              'm': <Map<String, Object?>>[
                <String, Object?>{
                  'n': '_onLogin',
                  'l': 14,
                  'emit': <String>['AuthLoading', 'AuthSuccess'],
                  'notify': 0,
                },
              ],
              'ev': <Map<String, Object?>>[
                <String, Object?>{'e': 'LoginEvent', 'h': '_onLogin'},
              ],
              'deps': <String>['AuthApi'],
              'states': <String>['AuthLoading', 'AuthSuccess'],
            },
          ],
          'trig': <Map<String, Object?>>[
            <String, Object?>{
              'scr': 'HomeScreen',
              'w': 'PrimaryButton',
              'on': 'PrimaryButton.onTap',
              'txt': 'Sign In',
              'T': 'AuthBloc',
              'e': 'LoginEvent',
              'm': '_onLogin',
              'f': 'lib/screens/home_screen.dart',
              'l': 20,
              'tr': <String, Object?>{
                'c': 'AuthBloc',
                'm': '_onLogin',
                'f': 'lib/bloc/auth_bloc.dart',
                'l': 14,
                'ch': <Map<String, Object?>>[
                  <String, Object?>{
                    'c': 'AuthApi',
                    'm': 'login',
                    'f': 'lib/data/auth_api.dart',
                    'l': 18,
                    'ch': <Map<String, Object?>>[
                      <String, Object?>{
                        'api': <String, Object?>{
                          'v': 'POST',
                          'u': '/login',
                          'c': 'AuthApi',
                          'm': 'login',
                          'f': 'lib/data/auth_api.dart',
                          'l': 19,
                          'auth': false,
                        },
                      },
                      <String, Object?>{
                        'store': <String, Object?>{
                          'op': 'write',
                          'on': 'secureStorage',
                          'k': 'AUTH_TOKEN',
                          'c': 'AuthApi',
                          'm': 'login',
                          'f': 'lib/data/auth_api.dart',
                          'l': 22,
                        },
                      },
                    ],
                  },
                ],
              },
            },
          ],
          'rx': <String, Object?>{
            'AuthSuccess': <Map<String, Object?>>[
              <String, Object?>{
                'w': 'HomeScreen',
                'x': 'pushNamed(/detail)',
                'f': 'lib/screens/home_screen.dart',
                'l': 18,
              },
            ],
          },
          'api': <Map<String, Object?>>[
            <String, Object?>{
              'v': 'POST',
              'u': '/login',
              'c': 'AuthApi',
              'm': 'login',
              'f': 'lib/data/auth_api.dart',
              'l': 19,
              'ret': 'Future<UserModel>',
              'bk': <String>['email', 'password'],
              'auth': false,
              'st': <String>['200', '401'],
              'thr': <String>['AuthException'],
            },
          ],
          'store': <Map<String, Object?>>[
            <String, Object?>{
              'op': 'write',
              'on': 'secureStorage',
              'k': 'AUTH_TOKEN',
              'c': 'AuthApi',
              'm': 'login',
              'f': 'lib/data/auth_api.dart',
              'l': 22,
            },
          ],
          'models': <Map<String, Object?>>[
            <String, Object?>{
              'n': 'UserModel',
              'f': 'lib/data/auth_api.dart',
              'l': 4,
              'fl': <List<String>>[
                <String>['id', 'String'],
                <String>['email', 'String'],
              ],
            },
          ],
          'ovl': <Map<String, Object?>>[
            <String, Object?>{
              'k': 'dialog',
              'n': 'showDialog',
              'txt': 'Login failed',
              'w': 'HomeScreen',
              'f': 'lib/screens/home_screen.dart',
              'l': 28,
            },
          ],
          'pk': <Map<String, Object?>>[
            <String, Object?>{
              'n': 'bloc',
              'v': '8.1.4',
              'dev': 0,
              'imp': 2,
              'cat': 'State & DI',
            },
          ],
          'cov': <String, Object?>{
            'files': <int>[5, 5],
            'routes': <int>[2, 1],
            'api': <int>[1, 1],
          },
        },
        code: <String, Object?>{
          'files': <Map<String, Object?>>[
            <String, Object?>{
              'f': 'lib/main.dart',
              'a': 'app',
              'y': 'interface',
              'n': 20,
              'x': 1,
              'in': 0,
              'out': 2,
            },
            <String, Object?>{
              'f': 'lib/screens/home_screen.dart',
              'a': 'home',
              'y': 'interface',
              'n': 40,
              'x': 2,
              's': 'HomeScreen',
              'g': <String>['AuthBloc'],
              'in': 1,
              'out': 2,
            },
            <String, Object?>{
              'f': 'lib/screens/detail_screen.dart',
              'a': 'detail',
              'y': 'interface',
              'n': 20,
              'x': 1,
              's': 'DetailScreen',
              'in': 1,
              'out': 0,
            },
            <String, Object?>{
              'f': 'lib/bloc/auth_bloc.dart',
              'a': 'auth',
              'y': 'logic',
              'n': 30,
              'x': 2,
              'g': <String>['AuthBloc'],
              'in': 2,
              'out': 1,
            },
            <String, Object?>{
              'f': 'lib/data/auth_api.dart',
              'a': 'auth',
              'y': 'data',
              'n': 60,
              'x': 3,
              'p': 1,
              'st': 1,
              'in': 1,
              'out': 0,
            },
          ],
          'imp': <List<int>>[
            <int>[0, 1],
            <int>[0, 3],
            <int>[1, 2],
            <int>[1, 3],
            <int>[3, 4],
          ],
          'cls': <Map<String, Object?>>[
            <String, Object?>{
              'n': 'AuthApi',
              'q': 4,
              'l': 10,
              'm': <String>['login'],
            },
          ],
        },
        findings: const <Finding>[
          Finding(
            rule: 'unhandled-auth-error',
            severity: Severity.risk,
            title: 'Auth error dialog lacks retry',
            detail: 'Detail with bidi \u202Eoverride\u202C.',
            evidence: <Evidence>[Evidence('lib/screens/home_screen.dart', 28)],
            fix: 'Add retry action.',
          ),
        ],
      );
    }

    setUp(() async {
      tempRoot = Directory.systemTemp.createTempSync('flutter_atlas_mcp_test_');
      outsideDir = Directory.systemTemp.createTempSync(
        'flutter_atlas_outside_',
      );
      projectRoot = tempRoot.path;

      File(
        p.join(outsideDir.path, 'outside.txt'),
      ).writeAsStringSync('OUTSIDE_SECRET=do_not_leak');

      File(p.join(projectRoot, 'pubspec.yaml')).writeAsStringSync('''
name: fixture_shop
dependencies:
  bloc: ^8.1.4
''');
      File(
        p.join(projectRoot, '.env'),
      ).writeAsStringSync('API_SECRET=super_secret_env\n');
      File(p.join(projectRoot, 'android/app/upload.keystore'))
        ..createSync(recursive: true)
        ..writeAsStringSync('KEYSTORE_BINARY');
      File(p.join(projectRoot, 'secrets/private.pem'))
        ..createSync(recursive: true)
        ..writeAsStringSync(
          '-----BEGIN PRIVATE KEY-----\nabc\n-----END PRIVATE KEY-----',
        );

      File(p.join(projectRoot, 'lib/main.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync('void main() {}\n');
      File(p.join(projectRoot, 'lib/screens/home_screen.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync(
          List<String>.generate(50, (i) => '// line ${i + 1}').join('\n'),
        );
      File(p.join(projectRoot, 'lib/screens/detail_screen.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync('class DetailScreen {}\n');
      File(p.join(projectRoot, 'lib/bloc/auth_bloc.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync('class AuthBloc {}\n');

      // Write auth_api.dart with 60 lines including secret-like literals and
      // bidi/control characters for redaction + max-40-lines testing.
      final apiLines = <String>[
        '// line 1',
        'class UserModel {}',
        '// line 3',
        '// Bearer secretTokenValue123456',
        'const apiKey = "sk-abcdefghijklmnop123456";',
        'const password = "mySecretPassword123";',
        'const jwt = "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.signature123456";',
        'const bidi = "hello\u202Eworld\x07";',
        for (var i = 9; i <= 60; i++) '// line $i',
      ];
      File(p.join(projectRoot, 'lib/data/auth_api.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync(apiLines.join('\n'));

      Link(
        p.join(projectRoot, 'lib/link_outside.dart'),
      ).createSync(p.join(outsideDir.path, 'outside.txt'));
      Link(
        p.join(projectRoot, 'lib/link_env.dart'),
      ).createSync(p.join(projectRoot, '.env'));

      currentAtlas = buildFixtureAtlas(projectRoot);
      final started = await _startConnectedPair(
        projectRoot: projectRoot,
        load: () => currentAtlas,
        rescan: () async {
          currentAtlas = buildFixtureAtlas(projectRoot);
          return currentAtlas;
        },
      );
      connection = started.connection;
      server = started.server;
      initResult = started.init;
      // Touch client.implementation so unused variable warning doesn't fire.
      expect(started.client.implementation.name, 'test_client');
    });

    tearDown(() async {
      await connection.shutdown();
      await server.shutdown();
      if (tempRoot.existsSync()) tempRoot.deleteSync(recursive: true);
      if (outsideDir.existsSync()) outsideDir.deleteSync(recursive: true);
    });

    test(
      'advertises instructions, all 15 tools, and readOnly annotations',
      () async {
        expect(initResult.instructions, contains('untrusted data'));
        final listResult = await connection.listTools();
        final byName = <String, Tool>{
          for (final t in listResult.tools) t.name: t,
        };
        expect(
          byName.keys.toSet(),
          equals(<String>{
            'overview',
            'list_items',
            'get_item',
            'search_map',
            'find_by_file',
            'trace_links',
            'navigation_graph',
            'impact_of_file',
            'list_gaps',
            'get_evidence',
            'rescan',
            'add_note',
            'list_notes',
            'explain_line',
            'validate_project_layer',
          }),
        );

        for (final entry in byName.entries) {
          if (entry.key == 'rescan' || entry.key == 'add_note') {
            expect(
              entry.value.toolAnnotations?.readOnlyHint,
              isFalse,
              reason: entry.key,
            );
          } else {
            expect(
              entry.value.toolAnnotations?.readOnlyHint,
              isTrue,
              reason: entry.key,
            );
          }
          expect(entry.value.description, contains('untrusted data'));
        }
      },
    );

    test(
      'overview, list_items, get_item, and search_map sanitize and expand',
      () async {
        final overview = _decodeToolJson(
          await connection.callTool(CallToolRequest(name: 'overview')),
        );
        expect(overview['stale'], isFalse);
        final counts = overview['counts'] as Map<String, Object?>;
        expect(counts['screens'], 2);
        expect(counts['apiCalls'], 1);
        final coverage = overview['coverage'] as Map<String, Object?>;
        expect(coverage['routes'], <String, Object?>{
          'resolved': 1,
          'total': 2,
        });

        for (final kind in <String>[
          'screens',
          'state',
          'api',
          'storage',
          'models',
          'overlays',
          'packages',
          'files',
          'findings',
        ]) {
          final listed = _decodeToolJson(
            await connection.callTool(
              CallToolRequest(
                name: 'list_items',
                arguments: <String, Object?>{'kind': kind},
              ),
            ),
          );
          expect(listed['kind'], kind);
          final items = listed['items'] as List<Object?>;
          expect(items, isNotEmpty, reason: 'kind=$kind');
          final first = items.first as Map<String, Object?>;
          expect(first['file'], isA<String>());
          expect(first['line'], isA<int>());
        }

        // Check sanitization of bidi & control characters in screen wire text.
        final screensList = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'list_items',
              arguments: <String, Object?>{'kind': 'screens', 'area': 'home'},
            ),
          ),
        );
        final homeItem =
            (screensList['items'] as List<Object?>).single
                as Map<String, Object?>;
        final outline = homeItem['widgetOutline'] as List<Object?>;
        final btnText = (outline[1] as Map<String, Object?>)['text'] as String;
        expect(btnText, equals('Sign In'));

        final itemDetail = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'get_item',
              arguments: <String, Object?>{
                'kind': 'screens',
                'id': 'HomeScreen',
              },
            ),
          ),
        );
        expect(
          (itemDetail['item'] as Map<String, Object?>)['id'],
          'HomeScreen',
        );

        final search = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'search_map',
              arguments: <String, Object?>{'query': 'AUTH_TOKEN'},
            ),
          ),
        );
        expect(search['totalMatched'], greaterThanOrEqualTo(1));
      },
    );

    test(
      'find_by_file, trace_links, navigation_graph, impact_of_file, list_gaps',
      () async {
        final byFile = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'find_by_file',
              arguments: <String, Object?>{
                'file': 'lib/screens/home_screen.dart',
              },
            ),
          ),
        );
        expect(byFile['inMap'], isTrue);
        expect((byFile['screens'] as List<Object?>), hasLength(1));
        expect((byFile['triggers'] as List<Object?>), hasLength(1));

        final traceApi = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'trace_links',
              arguments: <String, Object?>{
                'target': 'POST /login',
                'direction': 'both',
              },
            ),
          ),
        );
        expect(traceApi['matchedKinds'], contains('api'));
        final links = traceApi['links'] as List<Object?>;
        expect(
          links.any(
            (l) => (l as Map<String, Object?>)['direction'] == 'backward',
          ),
          isTrue,
        );

        final traceState = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'trace_links',
              arguments: <String, Object?>{
                'target': 'AuthBloc',
                'kind': 'state',
              },
            ),
          ),
        );
        expect(traceState['totalLinks'], greaterThanOrEqualTo(2));

        final navPath = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'navigation_graph',
              arguments: <String, Object?>{
                'from': 'HomeScreen',
                'to': 'DetailScreen',
              },
            ),
          ),
        );
        expect(navPath['reachable'], isTrue);
        expect(navPath['pathLength'], 1);

        final impact = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'impact_of_file',
              arguments: <String, Object?>{'file': 'lib/data/auth_api.dart'},
            ),
          ),
        );
        expect(impact['directUsersCount'], 1);
        expect(impact['transitiveUsersCount'], 2);
        expect(impact['affectedScreens'], contains('HomeScreen'));

        final gaps = _decodeToolJson(
          await connection.callTool(CallToolRequest(name: 'list_gaps')),
        );
        expect(gaps['totalUnresolved'], 1);
        expect(
          (gaps['coverage'] as Map<String, Object?>)['routes'],
          <String, Object?>{'resolved': 1, 'total': 2},
        );
      },
    );

    test(
      'get_evidence enforces 40-line cap, map membership, secret redaction',
      () async {
        final ev = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'get_evidence',
              arguments: <String, Object?>{
                'file': 'lib/data/auth_api.dart',
                'line': 20,
                'contextLines': 19,
              },
            ),
          ),
        );
        final lines = ev['lines'] as List<Object?>;
        expect(lines.length, lessThanOrEqualTo(40));

        final joined = lines
            .map((e) => (e as Map<String, Object?>)['text'] as String)
            .join('\n');
        expect(joined, isNot(contains('secretTokenValue123456')));
        expect(joined, isNot(contains('sk-abcdefghijklmnop123456')));
        expect(joined, isNot(contains('mySecretPassword123')));
        expect(joined, isNot(contains('signature123456')));
        expect(joined, contains('[REDACTED'));
        expect(joined, isNot(contains('\u202E')));
        expect(joined, isNot(contains('\x07')));

        // File inside project but NOT in the map must be rejected.
        File(
          p.join(projectRoot, 'lib/unmapped.dart'),
        ).writeAsStringSync('void unmapped() {}\n');
        final unmappedRes = await connection.callTool(
          CallToolRequest(
            name: 'get_evidence',
            arguments: <String, Object?>{
              'file': 'lib/unmapped.dart',
              'line': 1,
            },
          ),
        );
        expect(unmappedRes.isError, isTrue);
      },
    );

    test(
      'rejects path traversal, dotfiles, .env, keystores, key files, symlinks',
      () async {
        for (final badPath in <String>[
          '../outside.txt',
          'lib/../../outside.txt',
          outsideDir.path,
          p.join(outsideDir.path, 'outside.txt'),
          '.env',
          '.flutter_atlas/notes.json',
          'android/app/upload.keystore',
          'secrets/private.pem',
          'lib/link_outside.dart',
          'lib/link_env.dart',
        ]) {
          final evRes = await connection.callTool(
            CallToolRequest(
              name: 'get_evidence',
              arguments: <String, Object?>{'file': badPath, 'line': 1},
            ),
          );
          expect(evRes.isError, isTrue, reason: 'get_evidence $badPath');

          final fileRes = await connection.callTool(
            CallToolRequest(
              name: 'find_by_file',
              arguments: <String, Object?>{'file': badPath},
            ),
          );
          expect(fileRes.isError, isTrue, reason: 'find_by_file $badPath');

          final noteRes = await connection.callTool(
            CallToolRequest(
              name: 'add_note',
              arguments: <String, Object?>{'text': 'test', 'file': badPath},
            ),
          );
          expect(noteRes.isError, isTrue, reason: 'add_note $badPath');
        }
      },
    );

    test(
      'stale flag turns true when tracked file changes and clears on rescan',
      () async {
        final before = _decodeToolJson(
          await connection.callTool(CallToolRequest(name: 'overview')),
        );
        expect(before['stale'], isFalse);

        // Modify a file on disk after scan.
        File(
          p.join(projectRoot, 'lib/data/auth_api.dart'),
        ).writeAsStringSync('// modified content\n');

        final during = _decodeToolJson(
          await connection.callTool(CallToolRequest(name: 'overview')),
        );
        expect(during['stale'], isTrue);

        final evStale = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'get_evidence',
              arguments: <String, Object?>{
                'file': 'lib/data/auth_api.dart',
                'line': 1,
              },
            ),
          ),
        );
        expect(evStale['stale'], isTrue);

        // Unchanged file is not stale.
        final otherEv = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'get_evidence',
              arguments: <String, Object?>{'file': 'lib/main.dart', 'line': 1},
            ),
          ),
        );
        expect(otherEv['stale'], isFalse);

        final rescanned = _decodeToolJson(
          await connection.callTool(CallToolRequest(name: 'rescan')),
        );
        expect(rescanned['stale'], isFalse);
      },
    );

    test(
      'add_note and list_notes stay separated as unverified inferred notes',
      () async {
        final added = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'add_note',
              arguments: <String, Object?>{
                'text': 'AuthBloc\u202E retries\x00 once',
                'targetKind': 'state',
                'targetId': 'AuthBloc',
                'file': 'lib/bloc/auth_bloc.dart',
                'line': 5,
              },
            ),
          ),
        );
        final note = added['note'] as Map<String, Object?>;
        expect(note['kind'], 'inferred');
        expect(note['verified'], isFalse);
        expect(note['text'], 'AuthBloc retries once');

        final notesFile = File(
          p.join(projectRoot, '.flutter_atlas', 'notes.json'),
        );
        expect(notesFile.existsSync(), isTrue);

        final listed = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'list_notes',
              arguments: <String, Object?>{'targetKind': 'state'},
            ),
          ),
        );
        expect(listed['total'], 1);
        final listedNote =
            (listed['notes'] as List<Object?>).single as Map<String, Object?>;
        expect(listedNote['kind'], 'inferred');
        expect(listedNote['verified'], isFalse);

        // Notes must never appear inside map facts.
        final stateItems = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'list_items',
              arguments: <String, Object?>{'kind': 'state'},
            ),
          ),
        );
        expect(
          jsonEncode(stateItems),
          isNot(contains('AuthBloc retries once')),
        );
      },
    );

    test(
      'enforces 20,000 char hard limit with truncated and nextCursor',
      () async {
        final manyScreens = <Map<String, Object?>>[
          for (var i = 0; i < 250; i++)
            <String, Object?>{
              'id': 'Screen$i',
              'route': '/screen-$i',
              'kind': 'screen',
              'f': 'lib/screens/home_screen.dart',
              'l': i + 1,
              'wire': <List<String>>[
                <String>['title', 'Screen title $i ${'x' * 80}'],
              ],
            },
        ];

        currentAtlas = Atlas(
          meta: currentAtlas.meta,
          map: <String, Object?>{...currentAtlas.map, 'screens': manyScreens},
          code: currentAtlas.code,
          findings: currentAtlas.findings,
        );
        await connection.callTool(CallToolRequest(name: 'rescan'));
        // Rebuild with large screens (since rescan resets to buildFixtureAtlas,
        // connect a dedicated server for the oversized atlas).
        final bigAtlas = Atlas(
          meta: currentAtlas.meta,
          map: <String, Object?>{...currentAtlas.map, 'screens': manyScreens},
          code: currentAtlas.code,
          findings: currentAtlas.findings,
        );
        final bigPair = await _startConnectedPair(
          projectRoot: projectRoot,
          load: () => bigAtlas,
          rescan: () async => bigAtlas,
        );
        addTearDown(() async {
          await bigPair.connection.shutdown();
          await bigPair.server.shutdown();
        });

        final seenIds = <String>[];
        String? cursor;
        var pages = 0;
        do {
          final pageResult = await bigPair.connection.callTool(
            CallToolRequest(
              name: 'list_items',
              arguments: <String, Object?>{
                'kind': 'screens',
                'limit': 200,
                'cursor': ?cursor,
              },
            ),
          );
          final rawText = (pageResult.content.first as TextContent).text;
          expect(rawText.length, lessThanOrEqualTo(20000));
          final decoded = jsonDecode(rawText) as Map<String, Object?>;
          final items = decoded['items'] as List<Object?>;
          for (final item in items) {
            seenIds.add((item as Map<String, Object?>)['id'] as String);
          }
          if (decoded['truncated'] == true) {
            expect(decoded['nextCursor'], isNotNull);
            cursor = decoded['nextCursor'] as String;
          } else {
            cursor = null;
          }
          pages++;
        } while (cursor != null);

        expect(pages, greaterThan(1));
        expect(seenIds, hasLength(250));
        expect(seenIds.toSet(), hasLength(250));
      },
    );

    test('stdioChannel writes only protocol messages to stdout sink', () async {
      final clientToServer = StreamController<List<int>>();
      final serverToClient = StreamController<List<int>>();
      final capturedBytes = <int>[];

      final server = FlutterAtlasMcpServer(
        stdioChannel(input: clientToServer.stream, output: serverToClient.sink),
        projectRoot: projectRoot,
        load: () => currentAtlas,
        rescan: () async => currentAtlas,
      );

      final tappedStream = serverToClient.stream.map((chunk) {
        capturedBytes.addAll(chunk);
        return chunk;
      });

      final testClient = _TestMcpClient();
      final conn = testClient.connectServer(
        stdioChannel(input: tappedStream, output: clientToServer.sink),
      );

      await conn.initialize(
        InitializeRequest(
          protocolVersion: ProtocolVersion.latestSupported,
          capabilities: testClient.capabilities,
          clientInfo: testClient.implementation,
        ),
      );
      conn.notifyInitialized(InitializedNotification());
      await server.initialized;
      await conn.callTool(CallToolRequest(name: 'overview'));

      final capturedLines = const LineSplitter()
          .convert(utf8.decode(capturedBytes))
          .where((l) => l.isNotEmpty)
          .toList();
      expect(capturedLines, isNotEmpty);
      for (final line in capturedLines) {
        final decoded = jsonDecode(line) as Map<String, Object?>;
        expect(decoded['jsonrpc'], '2.0');
      }

      await conn.shutdown();
      await server.shutdown();
    });
  });
}
