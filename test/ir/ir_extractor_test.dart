import 'dart:io';

import 'package:flutter_atlas/src/ir/ir_extractor.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('flutter_atlas_ir_test_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  void writeProjectFile(String relativePath, String content) {
    final file = File(p.join(tempDir.path, relativePath));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(content);
  }

  void writeProjectBytes(String relativePath, List<int> bytes) {
    final file = File(p.join(tempDir.path, relativePath));
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes);
  }

  group('extractIr', () {
    test('returns empty list for empty project and skips ignored files', () {
      expect(extractIr(tempDir.path), isEmpty);

      final libDir = Directory(p.join(tempDir.path, 'lib'))..createSync();
      expect(libDir.existsSync(), isTrue);
      expect(extractIr(tempDir.path), isEmpty);

      writeProjectFile('lib/model.g.dart', 'class IgnoredG {}');
      writeProjectFile('lib/state.freezed.dart', 'class IgnoredFreezed {}');
      writeProjectFile('lib/l10n/app_en.dart', 'class IgnoredL10n {}');
      writeProjectFile('lib/notes.txt', 'not dart');

      expect(extractIr(tempDir.path), isEmpty);
    });

    test(
      'extracts classes, enums, fields, methods, constructors, and vars',
      () {
        writeProjectFile('lib/models.dart', '''
import 'package:meta/meta.dart';

const String appName = 'Atlas';

@immutable
abstract class BaseItem extends Object with MixinA implements Equatable {
  static const String route = '/base';
  final String id;
  var count = 0;

  BaseItem(this.id);
  BaseItem.empty() : id = '';

  String get label => id;
  void refresh(int limit) {}
}

enum Status { active, idle }

String topHelper() => 'ok';
''');

        final result = extractIr(tempDir.path);
        expect(result, hasLength(1));

        final file = result.single;
        expect(file['f'], 'lib/models.dart');
        expect(file['err'], 0);
        expect(file['imports'], ['package:meta/meta.dart']);

        final classes = file['classes'] as List<Object?>;
        expect(classes, hasLength(2));

        final baseItem = classes[0] as Map<String, Object?>;
        expect(baseItem['n'], 'BaseItem');
        expect(baseItem['x'], 'Object');
        expect(baseItem['w'], ['MixinA']);
        expect(baseItem['i'], ['Equatable']);
        expect(baseItem['abs'], isTrue);
        expect(baseItem['an'], ['immutable']);
        expect(baseItem['fields'], {
          'route': 'String',
          'id': 'String',
          'count': '0',
        });

        final methods = (baseItem['m'] as List<Object?>)
            .cast<Map<String, Object?>>();
        expect(methods.map((m) => m['n']), [
          'new',
          'new.empty',
          'label',
          'refresh',
        ]);
        expect(methods[2]['p'], '');
        expect(methods[3]['ret'], 'void');
        expect(methods[3]['p'], '(int limit)');

        final statusEnum = classes[1] as Map<String, Object?>;
        expect(statusEnum['n'], 'Status');
        expect(statusEnum['enum'], isTrue);
        expect(statusEnum['abs'], isFalse);

        final vars = (file['vars'] as List<Object?>)
            .cast<Map<String, Object?>>();
        expect(vars, hasLength(2));
        expect(vars[0]['n'], 'appName');
        expect(vars[0]['s'], 'Atlas');
        expect(vars[0]['t'], 'String');
        expect(vars[1]['n'], 'BaseItem.route');
        expect(vars[1]['s'], '/base');

        final funcs = (file['funcs'] as List<Object?>)
            .cast<Map<String, Object?>>();
        expect(funcs.map((fn) => fn['n']), ['var:appName', 'topHelper']);
        expect(funcs[1]['f'], 'lib/models.dart');
        final topOps = (funcs[1]['ops'] as List<Object?>)
            .cast<Map<String, Object?>>();
        expect(topOps.single['n'], '#ret');
        expect(topOps.single['s'], 'ok');
      },
    );

    test(
      'extracts navigation calls with enclosing callback and call stack',
      () {
        writeProjectFile('lib/nav.dart', '''
class HomeScreen {
  void openDetails(dynamic context) {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => const DetailScreen(title: 'Details'),
      ),
    );
  }
}
''');

        final result = extractIr(tempDir.path);
        final classes = result.single['classes'] as List<Object?>;
        final methods =
            (classes.single as Map<String, Object?>)['m'] as List<Object?>;
        final ops =
            ((methods.single as Map<String, Object?>)['ops'] as List<Object?>)
                .cast<Map<String, Object?>>();

        expect(ops.map((o) => o['n']), [
          'push',
          'MaterialPageRoute',
          'DetailScreen',
        ]);

        final pushOp = ops[0];
        expect(pushOp['t'], 'Navigator');
        expect(pushOp['ta'], '<void>');
        expect(pushOp['pa'], hasLength(2));

        final routeOp = ops[1];
        expect(routeOp['in'], ['Navigator.push']);

        final detailOp = ops[2];
        expect(detailOp['new'], isTrue);
        expect(detailOp['on'], 'MaterialPageRoute.builder');
        expect(detailOp['in'], ['Navigator.push', 'MaterialPageRoute']);
        expect(detailOp['ns'], {'title': 'Details'});
      },
    );

    test(
      'extracts string literals with usage slots and filters comparisons',
      () {
        writeProjectFile('lib/strings.dart', '''
import 'dart:core';

String formatGreeting(String name, String? fallback) {
  final greeting = 'Hello \$name';
  var msg = 'Default';
  msg = 'Updated' ' value';
  if (msg == 'skip_comparison') {
    return 'Matched';
  }
  showBanner('first', fallback ?? 'second', label: 'Named');
  return 'Done';
}
''');

        final result = extractIr(tempDir.path);
        final strs = (result.single['strs'] as List<Object?>)
            .cast<Map<String, Object?>>();

        expect(strs.any((s) => s['s'] == 'dart:core'), isFalse);
        expect(strs.any((s) => s['s'] == 'skip_comparison'), isFalse);

        final byValue = {for (final s in strs) s['s'] as String: s};
        expect(byValue['Hello {name}']?['bind'], 'greeting');
        expect(byValue['Default']?['bind'], 'msg');
        expect(byValue['Updated value']?['bind'], 'msg');
        expect(byValue['Matched']?['ret'], isTrue);
        expect(byValue['first']?['call'], 'showBanner');
        expect(byValue['first']?['arg'], isNull);
        expect(byValue['second']?['call'], 'showBanner');
        expect(byValue['second']?['arg'], '#1');
        expect(byValue['Named']?['call'], 'showBanner');
        expect(byValue['Named']?['arg'], 'label');
        expect(byValue['Done']?['ret'], isTrue);
      },
    );

    test('extracts conditional ops, switches, refs, and synthetic ops', () {
      writeProjectFile('lib/flows.dart', '''
class FlowController {
  dynamic state;

  void handle(dynamic res, Object err, String mode) {
    if (kIsWeb) {
      logWeb();
    }
    final items = [
      if (res.statusCode == 200) Badge(),
    ];
    switch (mode) {
      case 'fast':
        runFast();
      case 'slow' when err is FormatException:
        throw StateError('bad');
    }
    try {
      state = 'loading';
    } on FormatException catch (e) {
      recover();
    } catch (e) {
      fail();
    }
  }
}
''');

      final result = extractIr(tempDir.path);
      final file = result.single;

      final refs = (file['refs'] as List<Object?>).cast<Map<String, Object?>>();
      expect(
        refs.map((r) => r['r']),
        containsAll(['kIsWeb', 'res.statusCode']),
      );

      final classes = file['classes'] as List<Object?>;
      final methods =
          (classes.single as Map<String, Object?>)['m'] as List<Object?>;
      final ops =
          ((methods.single as Map<String, Object?>)['ops'] as List<Object?>)
              .cast<Map<String, Object?>>();

      final logWeb = ops.firstWhere((o) => o['n'] == 'logWeb');
      expect(logWeb['if'], 'kIsWeb');

      final statusOp = ops.firstWhere((o) => o['n'] == '#status');
      expect(statusOp['s'], 'res.statusCode == 200');

      final badgeOp = ops.firstWhere((o) => o['n'] == 'Badge');
      expect(badgeOp['if'], 'res.statusCode == 200');

      final runFast = ops.firstWhere((o) => o['n'] == 'runFast');
      expect(runFast['case'], "'fast'");

      final isOp = ops.firstWhere((o) => o['n'] == '#is');
      expect(isOp['s'], 'FormatException');

      final throwOp = ops.firstWhere((o) => o['n'] == '#throw');
      expect(throwOp['s'], "StateError('bad')");

      final setOp = ops.firstWhere((o) => o['n'] == '#set');
      expect(setOp['s'], "'loading'");

      final catches = ops.where((o) => o['n'] == '#catch').toList();
      expect(catches.map((c) => c['s']), ['FormatException', 'any']);
    });

    test('handles syntax errors and unreadable files without crashing', () {
      writeProjectFile('lib/a_broken.dart', '''
class BrokenWidget {
  void build( {
    callSomething('still parsed');
''');
      writeProjectBytes('lib/b_unreadable.dart', [0xFF, 0xFE, 0x00, 0x80]);
      writeProjectFile('lib/c_valid.dart', 'void ok() {}');

      final result = extractIr(tempDir.path);
      expect(result, hasLength(3));

      final broken = result[0];
      expect(broken['f'], 'lib/a_broken.dart');
      expect(broken['err'] as int, greaterThan(0));
      expect((broken['classes'] as List<Object?>), isNotEmpty);

      final unreadable = result[1];
      expect(unreadable['f'], 'lib/b_unreadable.dart');
      expect(unreadable['err'], 1);
      expect(unreadable['lines'], 0);
      expect(unreadable['readError'], isA<String>());
      expect(unreadable['classes'], isEmpty);

      final valid = result[2];
      expect(valid['f'], 'lib/c_valid.dart');
      expect(valid['err'], 0);
      expect(valid['funcs'], hasLength(1));
    });
  });
}
