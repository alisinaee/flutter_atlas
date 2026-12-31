import 'dart:io';

import 'package:flutter_atlas/src/code/git_history.dart';
import 'package:test/test.dart';

import '../scan/fixture.dart';

void main() {
  test('counts changes of a project inside a larger repository', () {
    final fixture = Fixture({'apps/shop/lib/main.dart': 'void main() {}\n'});
    addTearDown(fixture.dispose);
    void git(List<String> arguments) {
      final result = Process.runSync('git', [
        '-C',
        fixture.root,
        '-c',
        'user.name=test',
        '-c',
        'user.email=test@example.com',
        '-c',
        'commit.gpgsign=false',
        ...arguments,
      ]);
      expect(result.exitCode, 0, reason: '${result.stderr}');
    }

    git(['init', '-q']);
    git(['add', '-A']);
    git(['commit', '-qm', 'one']);
    fixture.write('apps/shop/lib/main.dart', 'void main() => print(1);\n');
    fixture.write('apps/shop/lib/caf\u00e9.dart', 'class Cafe {}\n');
    fixture.write('other/lib/main.dart', 'void main() {}\n');
    git(['add', '-A']);
    git(['commit', '-qm', 'two']);

    final history = readGitHistory(fixture.path('apps/shop'))!;
    expect(history.fileChanges['lib/main.dart'], 2);
    expect(history.fileChanges['lib/caf\u00e9.dart'], 1);
    expect(history.fileChanges, hasLength(2));
  });
}
