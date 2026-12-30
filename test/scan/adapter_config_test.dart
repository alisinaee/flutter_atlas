import 'dart:io';

import 'package:flutter_atlas/flutter_atlas.dart';
import 'package:test/test.dart';

import 'fixture.dart';

Matcher _failsWith(String text) => throwsA(
  isA<AtlasException>().having((e) => e.message, 'message', contains(text)),
);

void main() {
  test('reads adapters, limits and panel settings', () {
    final config = AtlasConfig.parse('''
nav_helpers: [{call: AppNav.open, target_arg: page}]
api_clients:
  - {call: Gateway.send, path_arg: 0, method: post, body_arg: body}
state_bases: [{base: BaseController, kind: Controller}]
storage_clients: [{call: remember, op: write, key_arg: 0}]
deny_imports:
  - {from: domain, to: 'lib/data/**', reason: Keep apart., severity: risk}
max_import_cycles: 0
min_translation_coverage: 95.5
panel: {landing: overview, hidden_tabs: [packages], order: [big, 'custom:pay']}
''');
    expect(config.warnings, isEmpty);
    expect(config.adapters.navigation.single.routeKind, 'push');
    expect('${config.adapters.navigation.single.target}', 'page');
    expect(config.adapters.api.single.method, 'POST');
    expect(config.adapters.states.single.kind, 'Controller');
    expect(config.adapters.storage.single.call.type, isNull);
    expect(config.denyImports.single.to, 'lib/data/**');
    expect(config.denyImports.single.severity, Severity.risk);
    expect(config.maxImportCycles, 0);
    expect(config.minTranslationCoverage, 95.5);
    expect(config.panel.order, ['big', 'custom:pay']);
  });

  test('an old configuration has no adapters or limits', () {
    final config = AtlasConfig.parse('name: x\nrules: {empty-handler: off}\n');
    expect(config.warnings, isEmpty);
    expect(config.adapters.isEmpty, isTrue);
    expect(config.denyImports, isEmpty);
    expect(config.maxImportCycles, isNull);
    expect(config.panel.hiddenTabs, isEmpty);
  });

  test('warns about each bad entry and ignores it', () {
    for (final (yaml, problem) in [
      ('nav_helpers: {call: a}', 'must be a list'),
      ('nav_helpers: [x]', 'must be a map'),
      ('nav_helpers: [{target_arg: 0}]', '"call" is missing'),
      ('nav_helpers: [{call: a.b.c, target_arg: 0}]', 'Type.member'),
      ('nav_helpers: [{call: a}]', '"target_arg" is missing'),
      ('nav_helpers: [{call: a, target_arg: -1}]', 'position'),
      ('nav_helpers: [{call: a, target_arg: 0, route_kind: jump}]', 'one of'),
      ('api_clients: [{call: a, path_arg: 0}]', 'is missing'),
      ('api_clients: [{call: a, path_arg: 0, method: FETCH}]', 'one of'),
      ('api_clients: [{call: a, path_arg: 0, method_arg: [1]}]', 'position'),
      (
        'api_clients: [{call: a, path_arg: 0, method: GET, method_arg: m}]',
        'not both',
      ),
      ('state_bases: [{base: B}]', '"kind" is missing'),
      ('storage_clients: [{call: a, op: wipe}]', 'one of'),
      ('deny_imports: [{from: domain}]', '"to" is missing'),
    ]) {
      final config = AtlasConfig.parse(yaml);
      expect(config.warnings.join(), contains(problem), reason: yaml);
      expect(config.adapters.isEmpty, isTrue, reason: yaml);
      expect(config.denyImports, isEmpty, reason: yaml);
    }
  });

  test('drops only the bad part where the rest is usable', () {
    final config = AtlasConfig.parse('''
nav_helpers: [{call: a, target_arg: 0, colour: red}]
deny_imports: [{from: a, to: b, severity: fatal}]
max_import_cycles: -1
min_translation_coverage: 101
panel: {hidden_tabs: [coverage, packages], landing: 3}
''');
    expect(config.adapters.navigation, hasLength(1));
    expect(config.denyImports.single.severity, isNull);
    expect(config.maxImportCycles, isNull);
    expect(config.minTranslationCoverage, isNull);
    expect(config.panel.hiddenTabs, ['packages']);
    expect(config.panel.landing, isNull);
    expect(config.warnings, hasLength(6));
  });

  group('refuses', () {
    late Fixture fixture;
    setUp(() => fixture = Fixture.app());
    tearDown(() => fixture.dispose());

    test('a configuration over 256 KB', () {
      fixture.write('flutter_atlas.yaml', '# ${'x' * (256 * 1024)}\n');
      expect(() => AtlasConfig.load(fixture.root), _failsWith('256 KB'));
    });

    test('a configuration that is a symbolic link', () {
      fixture.write('elsewhere.yaml', 'name: x\n');
      Link(
        fixture.path('flutter_atlas.yaml'),
      ).createSync(fixture.path('elsewhere.yaml'));
      expect(() => AtlasConfig.load(fixture.root), _failsWith('symbolic link'));
    }, testOn: '!windows');
  });
}
