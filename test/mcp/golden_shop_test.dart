import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_mcp/client.dart';
import 'package:dart_mcp/stdio.dart';
import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/mcp/mcp_server.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

final class _GoldenMcpClient extends MCPClient {
  _GoldenMcpClient()
    : super(Implementation(name: 'golden_test_client', version: '1.0.0'));
}

Map<String, Object?> _decodeToolJson(CallToolResult result) {
  expect(result.isError, isNot(true));
  final text = (result.content.first as TextContent).text;
  expect(text.length, lessThanOrEqualTo(20000));
  return jsonDecode(text) as Map<String, Object?>;
}

void main() {
  final mapFile = File('.reference/golden/shop.map.json');
  final codeFile = File('.reference/golden/shop.code.json');
  final shopAppDir = Directory(
    '.reference/apps/Flutter-TDD-Clean-Architecture-E-Commerce-App',
  );
  final goldenAbsent = !mapFile.existsSync() || !codeFile.existsSync();

  group(
    'Golden shop data round trips',
    skip: goldenAbsent
        ? 'Skipped because .reference/golden/shop.{map,code}.json is absent.'
        : null,
    () {
      late Atlas shopAtlas;
      late Directory tempProjectDir;
      late String projectRoot;
      late _GoldenMcpClient client;
      late ServerConnection connection;
      late FlutterAtlasMcpServer server;

      setUp(() async {
        final rawMap =
            jsonDecode(mapFile.readAsStringSync()) as Map<String, Object?>;
        final rawCode =
            jsonDecode(codeFile.readAsStringSync()) as Map<String, Object?>;
        shopAtlas = Atlas(
          meta: AtlasMeta(
            name: rawMap['name'] as String? ?? 'EShop',
            package: 'eshop',
            generatedAt: DateTime.utc(2026, 2, 12),
            toolVersion: '0.1.0',
            commit: rawMap['commit'] as String?,
          ),
          map: rawMap,
          code: rawCode,
          findings: const <Finding>[],
        );

        tempProjectDir = Directory.systemTemp.createTempSync(
          'flutter_atlas_shop_notes_',
        );
        projectRoot = shopAppDir.existsSync()
            ? shopAppDir.path
            : tempProjectDir.path;

        final clientToServer = StreamController<List<int>>();
        final serverToClient = StreamController<List<int>>();
        server = FlutterAtlasMcpServer(
          stdioChannel(
            input: clientToServer.stream,
            output: serverToClient.sink,
          ),
          projectRoot: projectRoot,
          load: () => shopAtlas,
          rescan: () async => shopAtlas,
        );
        client = _GoldenMcpClient();
        connection = client.connectServer(
          stdioChannel(
            input: serverToClient.stream,
            output: clientToServer.sink,
          ),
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
      });

      tearDown(() async {
        final notesDir = Directory(p.join(projectRoot, '.flutter_atlas'));
        if (projectRoot == tempProjectDir.path && tempProjectDir.existsSync()) {
          tempProjectDir.deleteSync(recursive: true);
        } else if (notesDir.existsSync()) {
          notesDir.deleteSync(recursive: true);
        }
        if (tempProjectDir.existsSync()) {
          tempProjectDir.deleteSync(recursive: true);
        }
        await connection.shutdown();
        await server.shutdown();
      });

      test('exercises all tools against golden shop map and code', () async {
        final overview = _decodeToolJson(
          await connection.callTool(CallToolRequest(name: 'overview')),
        );
        final counts = overview['counts'] as Map<String, Object?>;
        expect(counts['screens'], 16);
        expect(counts['navigationEdges'], 21);
        expect(counts['stateHolders'], 10);
        expect(counts['apiCalls'], 11);
        expect(counts['files'], 137);
        expect(counts['findings'], 6);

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
          final res = _decodeToolJson(
            await connection.callTool(
              CallToolRequest(
                name: 'list_items',
                arguments: <String, Object?>{'kind': kind, 'limit': 20},
              ),
            ),
          );
          expect((res['items'] as List<Object?>), isNotEmpty, reason: kind);
        }

        final signIn = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'get_item',
              arguments: <String, Object?>{
                'kind': 'screens',
                'id': 'SignInView',
              },
            ),
          ),
        );
        expect((signIn['item'] as Map<String, Object?>)['route'], '/sign-in');

        final search = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'search_map',
              arguments: <String, Object?>{'query': 'delivery-info'},
            ),
          ),
        );
        expect(search['totalMatched'], greaterThan(0));

        final byFile = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'find_by_file',
              arguments: <String, Object?>{
                'file':
                    'lib/features/auth/presentation/views/authentication/signin_view.dart',
              },
            ),
          ),
        );
        expect(byFile['inMap'], isTrue);
        expect(byFile['truncated'], isTrue);
        expect(byFile['nextCursor'], isNotNull);
        final entries = byFile['entries'] as List<Object?>;
        expect(
          entries.any(
            (e) => (e as Map<String, Object?>)['section'] == 'screens',
          ),
          isTrue,
        );
        // Follow cursor to verify pagination completes.
        final byFilePage2 = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'find_by_file',
              arguments: <String, Object?>{
                'file':
                    'lib/features/auth/presentation/views/authentication/signin_view.dart',
                'cursor': byFile['nextCursor'] as String,
              },
            ),
          ),
        );
        expect((byFilePage2['entries'] as List<Object?>), isNotEmpty);

        final smallByFile = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'find_by_file',
              arguments: <String, Object?>{
                'file':
                    'lib/features/orders/presentation/views/order_view.dart',
              },
            ),
          ),
        );
        expect(smallByFile['truncated'], isFalse);
        expect((smallByFile['screens'] as List<Object?>), hasLength(1));

        final trace = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'trace_links',
              arguments: <String, Object?>{
                'target': 'POST {baseUrl}/carts',
                'direction': 'both',
              },
            ),
          ),
        );
        expect(trace['matchedKinds'], contains('api'));
        expect(trace['totalLinks'], greaterThanOrEqualTo(2));

        final navPath = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'navigation_graph',
              arguments: <String, Object?>{
                'from': 'SignInView',
                'to': 'OrderCheckoutView',
              },
            ),
          ),
        );
        expect(navPath['reachable'], isTrue);
        expect(navPath['pathLength'], greaterThanOrEqualTo(2));

        final impact = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'impact_of_file',
              arguments: <String, Object?>{
                'file': 'lib/core/error/failures.dart',
              },
            ),
          ),
        );
        expect(impact['directUsersCount'], greaterThan(10));
        expect(impact['totalUsersCount'], greaterThan(20));

        final gaps = _decodeToolJson(
          await connection.callTool(CallToolRequest(name: 'list_gaps')),
        );
        final coverage = gaps['coverage'] as Map<String, Object?>;
        expect(coverage['files'], <String, Object?>{
          'resolved': 136,
          'total': 137,
        });
        expect(coverage['routes'], <String, Object?>{
          'resolved': 21,
          'total': 21,
        });

        final noteAdded = _decodeToolJson(
          await connection.callTool(
            CallToolRequest(
              name: 'add_note',
              arguments: <String, Object?>{
                'text': 'Check CartRemoteDataSourceSourceImpl.deleteCart',
                'targetKind': 'findings',
                'targetId': 'unimplemented-in-flow',
              },
            ),
          ),
        );
        expect(
          (noteAdded['note'] as Map<String, Object?>)['verified'],
          isFalse,
        );

        final notesListed = _decodeToolJson(
          await connection.callTool(CallToolRequest(name: 'list_notes')),
        );
        expect(notesListed['total'], 1);

        final rescanned = _decodeToolJson(
          await connection.callTool(CallToolRequest(name: 'rescan')),
        );
        expect((rescanned['counts'] as Map<String, Object?>)['screens'], 16);

        if (shopAppDir.existsSync()) {
          final evidence = _decodeToolJson(
            await connection.callTool(
              CallToolRequest(
                name: 'get_evidence',
                arguments: <String, Object?>{
                  'file':
                      'lib/features/cart/data/data_sources/remote/cart_remote_data_source.dart',
                  'line': 67,
                  'contextLines': 5,
                },
              ),
            ),
          );
          expect((evidence['lines'] as List<Object?>), isNotEmpty);
        }
      });
    },
  );
}
