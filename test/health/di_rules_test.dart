import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/health/di_rules.dart';
import 'package:test/test.dart';

import 'fixture.dart';

List<Finding> _services(String source) => check(
  const ServiceNotRegisteredRule(),
  project(
    files: {'lib/di.dart': "import 'package:get_it/get_it.dart';\n$source"},
    ir: [
      {
        'f': 'lib/di.dart',
        'imports': ['package:get_it/get_it.dart'],
        'vars': [
          {'n': 'sl', 'src': 'GetIt.instance'},
        ],
      },
    ],
  ),
);

void main() {
  group('service-not-registered', () {
    test('reports a lookup with no registration', () {
      final findings = _services('''
void main() { sl.registerSingleton<Api>(Api()); sl<Cache>(); }
''');
      expect(places(findings.single), ['lib/di.dart:2']);
    });

    test('accepts a registered awaited instance', () {
      expect(
        _services('''
void main() async {
  final prefs = await Prefs.getInstance();
  sl.registerSingleton(prefs);
  sl<Prefs>();
}
'''),
        isEmpty,
      );
    });

    test('ignores a lookup that nothing calls', () {
      expect(
        _services('''
void main() { sl.registerSingleton<Api>(Api()); }
Cache get unused => sl<Cache>();
'''),
        isEmpty,
      );
    });

    test('stays silent when a registration cannot be read', () {
      expect(
        _services('''
void main() { sl.registerSingleton(make()); sl<Cache>(); }
'''),
        isEmpty,
      );
    });
  });
}
