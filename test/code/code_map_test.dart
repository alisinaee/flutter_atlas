import 'dart:io';

import 'package:flutter_atlas/src/code/area_layer.dart';
import 'package:flutter_atlas/src/code/code_map.dart';
import 'package:flutter_atlas/src/code/import_resolver.dart';
import 'package:flutter_atlas/src/code/scc.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  group('inferArea', () {
    test(
      'maps root files to app start and flat layer folders to their name',
      () {
        expect(inferArea('lib/main.dart'), 'app start');
        expect(inferArea('lib/src/app.dart'), 'app start');
        expect(inferArea('lib/src/model/settings.dart'), 'model');
        expect(inferArea('lib/ui/root.dart'), 'ui');
        expect(inferArea('lib/screens/login_screen.dart'), 'screens');
      },
    );

    test('supports feature-first and layer-first layouts uniformly', () {
      expect(
        inferArea('lib/features/auth/presentation/views/sign_in_view.dart'),
        'auth',
      );
      expect(inferArea('lib/core/network/network_info.dart'), 'core');
      expect(inferArea('lib/src/view/game/game_screen.dart'), 'game');
      expect(inferArea('lib/src/model/game/game.dart'), 'game');
      expect(
        inferArea('lib/ui/screens/artifact/artifact_screen.dart'),
        'artifact',
      );
      expect(
        inferArea('lib/modules/billing/pages/invoice_page.dart'),
        'billing',
      );
    });
  });

  group('inferLayer', () {
    test('prioritizes view/ui paths over names', () {
      expect(inferLayer('lib/ui/user_repository.dart', {}), 'interface');
      expect(inferLayer('lib/src/view/game_service.dart', {}), 'interface');
      expect(
        inferLayer('lib/features/auth/views/auth_repository.dart', {}),
        'interface',
      );
      expect(inferLayer('lib/data/home_screen.dart', {}), 'interface');
    });

    test('classifies data, domain, logic, interface, and shared', () {
      expect(
        inferLayer('lib/features/cart/data/cart_repository_impl.dart', {}),
        'data',
      );
      expect(inferLayer('lib/src/service/auth_service.dart', {}), 'data');
      expect(
        inferLayer('lib/features/cart/domain/cart_repository.dart', {}),
        'domain',
      );
      expect(
        inferLayer('lib/features/cart/presentation/bloc/cart_bloc.dart', {}),
        'logic',
      );
      expect(
        inferLayer('lib/src/model/game/game_controller.dart', {'state'}),
        'logic',
      );
      expect(
        inferLayer('lib/src/widgets/board_widget.dart', {'widget'}),
        'interface',
      );
      expect(inferLayer('lib/src/model/game/chess.dart', {}), 'domain');
      expect(inferLayer('lib/core/theme/app_theme.dart', {}), 'shared');
    });
  });

  group('resolveFileImports', () {
    test(
      'resolves package:, relative, exports, and parts while ignoring external',
      () {
        final known = {
          'lib/src/main.dart',
          'lib/src/a.dart',
          'lib/src/b.dart',
          'lib/src/b_part.dart',
          'lib/src/sub/c.dart',
        };
        final resolved = resolveFileImports(
          irEntry: {
            'imports': [
              'dart:async',
              'package:flutter/material.dart',
              'package:sample_app/src/a.dart',
              'sub/c.dart',
              './b.dart',
              '../missing.dart',
              'package:sample_app/src/main.dart', // self-import ignored
            ],
            'exports': ['package:sample_app/src/b.dart'],
            'parts': ['b_part.dart'],
          },
          filePath: 'lib/src/main.dart',
          packageName: 'sample_app',
          knownFiles: known,
        );

        expect(
          resolved,
          equals({
            'lib/src/a.dart',
            'lib/src/b.dart',
            'lib/src/b_part.dart',
            'lib/src/sub/c.dart',
          }),
        );
      },
    );
  });

  group('findStronglyConnectedComponents', () {
    test('finds cycles iteratively even on deep graphs', () {
      const count = 4000;
      final graph = <String, List<String>>{};
      for (var i = 0; i < count - 1; i++) {
        graph['n$i'] = ['n${i + 1}'];
      }
      graph['n${count - 1}'] = ['n0'];

      final sccs = findStronglyConnectedComponents(graph);
      expect(sccs, hasLength(1));
      expect(sccs.first, hasLength(count));
    });
  });

  group('buildCodeMap', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('flutter_atlas_code_test_');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('builds code map for synthetic project without git repo', () {
      _write(tempDir, 'pubspec.yaml', 'name: demo_app\nversion: 1.0.0\n');
      _write(
        tempDir,
        'lib/main.dart',
        "import 'package:demo_app/src/view/game/game_screen.dart';\nvoid main() {}\n",
      );
      _write(tempDir, 'lib/src/view/game/game_screen.dart', '''
import '../../model/game/game_repository.dart';
class GameScreen extends StatelessWidget {
  Widget build(context) {
    if (true) { return Container(); }
    return SizedBox();
  }
}
''');
      _write(tempDir, 'lib/src/model/game/game_repository.dart', '''
import 'game_entity.dart';
class GameRepository {
  void fetch() {
    for (var i = 0; i < 2; i++) {}
  }
}
''');
      _write(tempDir, 'lib/src/model/game/game_entity.dart', '''
import 'game_repository.dart';
class GameEntity extends Equatable {
  final String id;
  GameEntity(this.id);
}
''');
      _write(
        tempDir,
        'test/game_entity_test.dart',
        "import 'package:demo_app/src/model/game/game_repository.dart';\nvoid main() {}\n",
      );

      final ir = <Map<String, Object?>>[
        {
          'f': 'lib/main.dart',
          'lines': 2,
          'imports': ['package:demo_app/src/view/game/game_screen.dart'],
          'classes': <Object?>[],
        },
        {
          'f': 'lib/src/view/game/game_screen.dart',
          'lines': 7,
          'imports': ['../../model/game/game_repository.dart'],
          'classes': [
            {
              'n': 'GameScreen',
              'x': 'StatelessWidget',
              'i': <Object?>[],
              'l': 2,
              'fields': <String, Object?>{},
              'm': [
                {'n': 'build'},
              ],
            },
          ],
        },
        {
          'f': 'lib/src/model/game/game_repository.dart',
          'lines': 6,
          'imports': ['game_entity.dart'],
          'classes': [
            {
              'n': 'GameRepository',
              'x': null,
              'i': <Object?>[],
              'l': 2,
              'fields': <String, Object?>{},
              'm': [
                {'n': 'fetch'},
              ],
            },
          ],
        },
        {
          'f': 'lib/src/model/game/game_entity.dart',
          'lines': 5,
          'imports': ['game_repository.dart'],
          'classes': [
            {
              'n': 'GameEntity',
              'x': 'Equatable',
              'i': <Object?>[],
              'l': 2,
              'fields': {'id': 'String'},
              'm': [
                {'n': 'new'},
              ],
            },
          ],
        },
      ];

      final map = <String, Object?>{
        'screens': [
          {'id': 'GameScreen', 'f': 'lib/src/view/game/game_screen.dart'},
        ],
        'logic': <Object?>[],
        'api': [
          {'f': 'lib/src/model/game/game_repository.dart'},
        ],
        'store': <Object?>[],
      };

      final codeMap = buildCodeMap(ir: ir, map: map, projectRoot: tempDir.path);

      // Not a git repo: commit and churn counts must be absent, not an error.
      expect(codeMap.containsKey('commits'), isFalse);

      final files = codeMap['files'] as List<Object?>;
      expect(files, hasLength(4));

      final filesByPath = {for (final f in files) (f as Map)['f'] as String: f};
      expect(filesByPath['lib/main.dart']!['a'], 'app start');
      expect(filesByPath['lib/main.dart']!.containsKey('ch'), isFalse);

      final screenFile = filesByPath['lib/src/view/game/game_screen.dart']!;
      expect(screenFile['a'], 'game');
      expect(screenFile['y'], 'interface');
      expect(screenFile['s'], 'GameScreen');
      expect(screenFile['x'], 1);

      final repoFile = filesByPath['lib/src/model/game/game_repository.dart']!;
      expect(repoFile['a'], 'game');
      expect(repoFile['y'], 'data');
      expect(repoFile['p'], 1);
      expect(repoFile['t'], 1); // imported by test

      final entityFile = filesByPath['lib/src/model/game/game_entity.dart']!;
      expect(entityFile['a'], 'game');
      expect(entityFile['y'], 'domain');
      expect(entityFile['t'], 1); // matched by game_entity_test.dart stem

      expect(
        codeMap['imp'],
        equals([
          [0, 1],
          [1, 2],
          [2, 3],
          [3, 2],
        ]),
      );
      expect(codeMap['fc'], equals([2]));
      expect(codeMap['nviol'], 1);
      expect(
        codeMap['viol'],
        equals([
          {
            'a': 'lib/src/model/game/game_entity.dart',
            'b': 'lib/src/model/game/game_repository.dart',
            'w': 'domain \u2192 data',
          },
        ]),
      );

      // GameScreen (StatelessWidget) is filtered from cls; GameEntity (Equatable) is kept.
      final cls = codeMap['cls'] as List<Object?>;
      expect(cls.map((c) => (c as Map)['n']).toList(), [
        'GameRepository',
        'GameEntity',
      ]);
    });

    test(
      'handles missing pubspec, missing source files, and empty git repo',
      () {
        Process.runSync('git', ['init'], workingDirectory: tempDir.path);

        final codeMap = buildCodeMap(
          ir: [
            {
              'f': 'lib/missing.dart',
              'lines': 10,
              'imports': ['package:unknown/foo.dart'],
              'classes': <Object?>[],
            },
          ],
          map: const {},
          projectRoot: tempDir.path,
        );

        expect(codeMap.containsKey('commits'), isFalse);
        final files = codeMap['files'] as List<Object?>;
        final file = files.single as Map;
        expect(file['f'], 'lib/missing.dart');
        expect(file['x'], 0);
        expect(file.containsKey('ch'), isFalse);
      },
    );

    test('reads git commits and per-file churn when project is a git repo', () {
      _write(tempDir, 'pubspec.yaml', 'name: git_app\n');
      _write(tempDir, 'lib/main.dart', 'void main() {}\n');

      final initResult = Process.runSync('git', [
        'init',
      ], workingDirectory: tempDir.path);
      expect(initResult.exitCode, 0);
      Process.runSync('git', [
        'config',
        'user.email',
        'test@example.com',
      ], workingDirectory: tempDir.path);
      Process.runSync('git', [
        'config',
        'user.name',
        'Test User',
      ], workingDirectory: tempDir.path);
      Process.runSync('git', ['add', '.'], workingDirectory: tempDir.path);
      final commitResult = Process.runSync('git', [
        'commit',
        '-m',
        'Initial commit',
      ], workingDirectory: tempDir.path);
      expect(commitResult.exitCode, 0);

      final codeMap = buildCodeMap(
        ir: [
          {
            'f': 'lib/main.dart',
            'lines': 1,
            'imports': <Object?>[],
            'classes': <Object?>[],
          },
        ],
        map: const {},
        projectRoot: tempDir.path,
      );

      expect(codeMap['commits'], 1);
      final files = codeMap['files'] as List<Object?>;
      expect((files.single as Map)['ch'], 1);
    });
  });
}

void _write(Directory root, String relPath, String content) {
  final file = File(p.join(root.path, relPath));
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(content);
}
