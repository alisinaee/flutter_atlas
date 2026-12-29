import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/health/provider_rules.dart';
import 'package:test/test.dart';

import 'fixture.dart';

const _types = '''
class CartCubit {}
class UserCubit {}
''';

List<Finding> _run(
  String providing, {
  String lookup = 'context.read<CartCubit>()',
}) => check(
  const ProviderMissingRule(),
  project(
    files: {
      'lib/types.dart': _types,
      'lib/app.dart': providing,
      'lib/page.dart': 'build(context) {\n  $lookup;\n}',
    },
  ),
);

void main() {
  group('provider-missing', () {
    test('reports a type nobody provides, as a risk', () {
      final finding = _run(
        'a() => Provider<UserCubit>(create: (_) => x);',
      ).single;
      expect(finding.severity, Severity.risk);
      expect(places(finding), ['lib/page.dart:2']);
    });

    test('reads the type of a value from its declaration', () {
      expect(
        _run('''
class App {
  final CartCubit cart;
  build() => MultiProvider(providers: [Provider.value(value: cart)]);
}
'''),
        isEmpty,
      );
    });

    test('reads the type a create callback constructs', () {
      expect(_run('a() => BlocProvider(create: (_) => CartCubit());'), isEmpty);
    });

    test('stays silent for a value of unknown type', () {
      expect(_run('a() => Provider.value(value: make());'), isEmpty);
    });

    test('stays silent for a generic helper', () {
      expect(_run('a<T>(T item) => Provider<T>.value(value: item);'), isEmpty);
    });

    test('stays silent for a provider list built elsewhere', () {
      expect(_run('a() => MultiProvider(providers: all);'), isEmpty);
    });

    test('accepts a lookup that catches its failure', () {
      expect(
        _run('', lookup: 'try { context.read<CartCubit>(); } catch (_) {}'),
        isEmpty,
      );
    });
  });
}
