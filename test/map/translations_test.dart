import 'package:test/test.dart';

import 'map_fixture.dart';

void main() {
  test('arb files give totals, per-language counts, unused keys and rtl', () {
    final map = mapOfProject({
      'pubspec.yaml': 'name: demo\n',
      'lib/l10n/app_en.arb': '{"hello":"Hello","bye":"Bye","unusedKey":"x"}',
      'lib/l10n/app_fa.arb': '{"hello":"سلام"}',
      'lib/main.dart': r'''
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context) =>
      Text(AppLocalizations.of(context)!.hello + AppLocalizations.of(context)!.bye);
}
''',
    });

    final i18n = map['i18n'] as Map;
    expect(i18n['total'], 3);
    expect(i18n['unused'], 1);
    expect(i18n['ux'], ['unusedKey']);
    expect(i18n['rtl'], ['fa']);
    final langs = {for (final l in (i18n['langs'] as List)) (l as Map)['c']: l};
    expect(langs['en']!['n'], 3);
    expect(langs['fa']!['n'], 1);
  });

  test(
    'without translation files, literal UI text is reported as hard-coded',
    () {
      final map = mapOfProject({
        'pubspec.yaml': 'name: demo\n',
        'lib/main.dart': r'''
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context) => const Text('Welcome back');
}
''',
      });

      expect(map['i18n'], isNull);
      expect(listOf(map, 'hard').map((h) => h['s']), ['Welcome back']);
      expect(map['nhard'], 1);
      expect(
        listOf(map, 'find').map((f) => f['rule']),
        contains('hard-coded-text'),
      );
    },
  );
}
