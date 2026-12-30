import 'package:flutter_atlas/src/project/project_validator.dart';
import 'package:test/test.dart';

import 'fixture.dart';

void main() {
  test('lists layer, config and unused adapter problems', () {
    final project = Project();
    project.overrides({
      'suppressions': [
        {'id': 'x|y|z', 'reason': 'r'},
      ],
    });
    project.view('v', [
      {'type': 'video'},
    ]);
    final problems = validateProject(
      atlas: buildAtlas(
        extra: {
          'adp': [
            {'k': 'nav', 'call': 'Nav.go', 'n': 2},
            {'k': 'api', 'call': 'Api.sned', 'n': 0},
          ],
        },
      ),
      projectRoot: project.root,
      configWarnings: ['unknown key "foo"'],
    );
    expect(problems.map((p) => p.file), [
      'flutter_atlas/views/v.json',
      'flutter_atlas/overrides.json',
      'flutter_atlas.yaml',
      'flutter_atlas.yaml',
    ]);
    expect(problems.last.message, contains('"Api.sned" matched no call'));
    expect(problems.last.entry, 'adp[1]');
    expect(problems.first.toJson(), {
      'severity': 'error',
      'file': 'flutter_atlas/views/v.json',
      'entry': 'blocks[0].type',
      'message':
          'view "v", block 0 (video), field "type": '
          'unknown block type "video"',
    });
  });

  test('a clean project has no problems', () {
    final project = Project();
    expect(
      validateProject(atlas: buildAtlas(), projectRoot: project.root),
      isEmpty,
    );
  });
}
