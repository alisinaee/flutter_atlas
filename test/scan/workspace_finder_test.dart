import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/src/scan/workspace_finder.dart';
import 'package:test/test.dart';

import 'fixture.dart';

String _flutter(String name, [String extra = '']) =>
    'name: $name\ndependencies:\n  flutter:\n    sdk: flutter\n$extra';

Fixture _fixture(Map<String, String> files) {
  final fixture = Fixture(files);
  addTearDown(fixture.dispose);
  return fixture;
}

List<String> _paths(Workspace? workspace) => [
  for (final member in workspace?.members ?? const <WorkspaceMember>[])
    member.path,
];

void main() {
  test('a pub workspace with a glob entry, found from a member', () {
    final f = _fixture({
      'pubspec.yaml': 'name: root\nworkspace:\n  - packages/*\n  - tool\n',
      'packages/app/pubspec.yaml': _flutter('app'),
      'packages/core/pubspec.yaml': 'name: core\nworkspace: [example]\n',
      'packages/core/example/pubspec.yaml': _flutter('core_example'),
      'packages/notes/readme.md': '',
      'tool/pubspec.yaml': 'name: tool\n',
    });
    final search = findWorkspace(f.path('packages/app'));
    expect(search.warnings, isEmpty);
    expect(search.workspace!.root, f.root);
    expect(search.workspace!.kind, WorkspaceKind.pub);
    expect(_paths(search.workspace), [
      '.',
      'packages/app',
      'packages/core',
      'packages/core/example',
      'tool',
    ]);
    final app = search.workspace!.members[1];
    expect((app.name, app.isFlutter), ('app', true));
  });

  test('melos.yaml with ignore, and melos in the root pubspec', () {
    const packages = 'packages: ["**"]\nignore: ["**/example"]\n';
    for (final files in [
      {'melos.yaml': packages},
      {
        'pubspec.yaml':
            'name: root\nmelos:\n  packages: ["**"]\n'
            '  ignore: ["**/example"]\n',
      },
    ]) {
      final f = _fixture({
        ...files,
        'apps/shop/pubspec.yaml': _flutter('shop'),
        'apps/shop/example/pubspec.yaml': _flutter('demo'),
        'example/pubspec.yaml': _flutter('top_example'),
      });
      final workspace = findWorkspace(f.path('apps/shop')).workspace!;
      expect(workspace.kind, WorkspaceKind.melos);
      expect(_paths(workspace), contains('apps/shop'));
      expect(_paths(workspace).where((p) => p.endsWith('example')), isEmpty);
    }
  });

  test('a workspace list wins over melos, and must name the package', () {
    final f = _fixture({
      'pubspec.yaml': 'name: root\nworkspace: [a]\n',
      'melos.yaml': 'packages: ["*"]\n',
      'a/pubspec.yaml': _flutter('a'),
      'b/pubspec.yaml': _flutter('b'),
    });
    expect(findWorkspace(f.path('a')).workspace!.kind, WorkspaceKind.pub);
    expect(findWorkspace(f.path('b')).workspace!.kind, WorkspaceKind.melos);
  });

  test('stops at the repository root', () {
    final f = _fixture({
      'pubspec.yaml': 'name: root\nworkspace: [repo/a]\n',
      'repo/a/pubspec.yaml': _flutter('a'),
    });
    expect(findWorkspace(f.path('repo/a')).workspace, isNotNull);
    Directory(f.path('repo/.git')).createSync();
    expect(findWorkspace(f.path('repo/a')).workspace, isNull);
  });

  test('members outside the root and symbolic links are ignored', () {
    final outside = _fixture({
      'pubspec.yaml': _flutter('outside'),
      'sub/pubspec.yaml': _flutter('sub'),
    });
    final f = _fixture({
      'ws/pubspec.yaml':
          'name: root\nworkspace: [a, ../x, ${jsonEncode(outside.root)}, link, '
          'deep/sub, "l*"]\n',
      'ws/a/pubspec.yaml': _flutter('a'),
      'x/pubspec.yaml': _flutter('x'),
    });
    Link(f.path('ws/link')).createSync(outside.root);
    Link(f.path('ws/deep')).createSync(outside.root);
    expect(_paths(findWorkspace(f.path('ws')).workspace), ['.', 'a']);
  });

  test('windows absolute and backslash entries are ignored', () {
    final f = _fixture({
      'ws/pubspec.yaml':
          r'name: root'
          '\n'
          r'workspace: [a, "C:\\outside", "C:/outside", "\\\\server\\share", '
          r'"a\\b"]'
          '\n',
      'ws/a/pubspec.yaml': _flutter('a'),
    });
    expect(_paths(findWorkspace(f.path('ws')).workspace), ['.', 'a']);
  });

  test('malformed YAML and patterns are warnings, not errors', () {
    final f = _fixture({
      'pubspec.yaml': 'workspace: [a\n',
      'melos.yaml': 'packages: ["[", a]\n',
      'a/pubspec.yaml': _flutter('a'),
    });
    final search = findWorkspace(f.path('a'));
    expect(_paths(search.workspace), ['a']);
    expect(search.warnings, hasLength(2));
    expect(search.warnings.join(), contains('not valid YAML'));
    expect(search.warnings.join(), contains('not a valid workspace pattern'));
  });

  test('the number of folders walked is capped', () {
    final f = _fixture({'melos.yaml': 'packages: ["**"]\n'});
    for (var i = 0; i <= maxWorkspaceFolders; i++) {
      Directory(f.path('d$i')).createSync();
    }
    expect(findWorkspace(f.root).warnings.single, contains('More than'));
  });
}
