import 'dart:io';

import 'package:flutter_atlas/src/texts/text_catalog.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;

  void write(String path, String text) => File(p.join(root.path, path))
    ..createSync(recursive: true)
    ..writeAsStringSync(text);

  Map<String, Object?> build(
    List<String> files, [
    List<Map<String, Object?>> ir = const [],
  ]) => buildTextCatalog(projectRoot: root.path, files: files, ir: ir);

  Map<String, Object?> keyed(Map<String, Object?> catalog, String key) =>
      (catalog['keys']! as List).cast<Map<String, Object?>>().firstWhere(
        (entry) => entry['k'] == key,
      );

  setUp(() => root = Directory.systemTemp.createTempSync('texts_test'));
  tearDown(() => root.deleteSync(recursive: true));

  test('reads the configured folder and links each text to its lines', () {
    write('l10n.yaml', 'arb-dir: assets/lang\ntemplate-arb-file: app_fa.arb\n');
    write(
      'assets/lang/app_fa.arb',
      '{"@@locale":"fa","title":"وام","pay":"پرداخت"}',
    );
    write('assets/lang/app_en_US.arb', '{"title":"Loan"}');
    write('lib/l10n/intl_en.arb', '{}');
    write('lib/a.dart', '''
final a = locale.title;
final b = context.l10n.pay;
final c = AppLocalizations.of(context)!
    .title;
final d = item.title;
// locale.pay
''');
    final catalog = build(['lib/a.dart']);
    expect(catalog['langs'], ['fa', 'en_US']);
    expect(keyed(catalog, 'title')['v'], {'fa': 'وام', 'en_US': 'Loan'});
    expect(keyed(catalog, 'title')['u'], [
      [0, 1],
      [0, 4],
    ]);
    expect(keyed(catalog, 'pay')['u'], [
      [0, 2],
    ]);
  });

  test('reads nested JSON translations used with tr', () {
    write('assets/translations/en.json', '{"home":{"title":"Home"}}');
    write(
      'lib/a.dart',
      "Text('home.title'.tr());\nfinal x = 'home.other'.tr();",
    );
    expect(keyed(build(['lib/a.dart']), 'home.title')['u'], [
      [0, 1],
    ]);
  });

  test('lists texts written in code, without keys and logs', () {
    write('lib/a.dart', '//');
    final catalog = build(
      ['lib/a.dart'],
      [
        {
          'f': 'lib/a.dart',
          'strs': [
            {'s': 'ادامه', 'l': 1, 'call': 'button', 'arg': 'x'},
            {'s': 'Next', 'l': 2, 'call': 'Text', 'arg': ''},
            {'s': 'user_id', 'l': 3, 'call': 'read', 'arg': 'key'},
            {'s': 'خطا', 'l': 4, 'call': 'debugPrint', 'arg': ''},
          ],
        },
      ],
    );
    expect(
      [for (final t in catalog['fixed']! as List) (t as Map)['s']],
      ['ادامه', 'Next'],
    );
  });

  test('does not follow a translation link that leaves the project', () {
    final outside = Directory.systemTemp.createTempSync('outside');
    addTearDown(() => outside.deleteSync(recursive: true));
    File(
      p.join(outside.path, 'app_en.arb'),
    ).writeAsStringSync('{"secret":"x"}');
    write('lib/a.dart', '');
    Link(p.join(root.path, 'l10n')).createSync(outside.path);
    expect(build(['lib/a.dart'])['keys'], isEmpty);
  });
}
