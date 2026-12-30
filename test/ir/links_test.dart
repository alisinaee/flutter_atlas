import 'dart:io';

import 'package:flutter_atlas/src/ir/ir_extractor.dart';
import 'package:flutter_atlas/src/types/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test('links leading out of the project are not read', () {
    final temp = Directory.systemTemp.createTempSync('flutter_atlas_links_');
    addTearDown(() => temp.deleteSync(recursive: true));
    File(p.join(temp.path, 'outside', 'secret.dart'))
      ..createSync(recursive: true)
      ..writeAsStringSync('class Secret {}');
    final root = p.join(temp.path, 'app');
    File(p.join(root, 'lib', 'main.dart'))
      ..createSync(recursive: true)
      ..writeAsStringSync('void main() {}');
    Link(
      p.join(root, 'lib', 'linked'),
    ).createSync(p.join(temp.path, 'outside'));

    expect([for (final f in extractIr(root)) f['f']], ['lib/main.dart']);
    expect(
      [for (final u in Project.load(root).units) u.path],
      ['lib/main.dart'],
    );
  });
}
