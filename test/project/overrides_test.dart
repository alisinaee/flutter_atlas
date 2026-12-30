import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/flutter_atlas.dart' show Evidence;
import 'package:flutter_atlas/src/project/project_layer.dart';
import 'package:test/test.dart';

import 'fixture.dart';

Map<String, Object?> _edge({
  String action = 'resolve',
  String to = 'CheckoutScreen',
  Map<String, Object?>? at,
  String? reason = 'why',
}) => {
  'action': action,
  'from': 'CartScreen',
  'to': to,
  'evidence': at ?? evidence(3),
  'reason': ?reason,
};

Map<String, Object?> _api(
  String action,
  String path, {
  String method = 'POST',
  int line = 4,
  Map<String, Object?> more = const {},
}) => {
  'action': action,
  'match': {'method': method, 'path': path},
  'evidence': evidence(line),
  'reason': 'why',
  ...more,
};

List<String> _errors(ProjectView view) => [
  for (final problem in view.problems)
    if (problem.severity == ProblemSeverity.error) problem.message,
];

List<Map<String, Object?>> _list(ProjectView view, String key) =>
    ((view.map[key] as List<Object?>?) ?? const []).cast();

void main() {
  late Project project;
  setUp(() => project = Project());

  test('a project without a layer changes nothing', () {
    final atlas = buildAtlas(findings: [finding('r', 't')]);
    final view = project.apply(atlas);
    expect(view.isEmpty, isTrue);
    expect(view.map, atlas.map);
    expect(view.findings, atlas.findings);
    expect(view.problems, isEmpty);
    expect(ProjectLayer.empty.isEmpty, isTrue);
  });

  test('resolve moves an unresolved navigation to the edges', () {
    project.overrides({
      'edges': [_edge()],
    });
    final view = project.apply();
    expect(view.isEmpty, isFalse);
    expect(view.map.containsKey('unres'), isFalse);
    expect(_list(view, 'edges').single, {
      'a': 'CartScreen',
      'b': 'CheckoutScreen',
      'f': cartFile,
      'l': 3,
      'src': {'kind': 'override', 'file': cartFile, 'line': 3, 'reason': 'why'},
    });
    expect(view.coverage['routes']!.toJson(), {
      'total': 1,
      'resolved': 0,
      'byOverride': 1,
    });
    expect(view.status.applied, 1);
    expect(view.problems, isEmpty);
  });

  test('two destinations of one line count once, a repeat not at all', () {
    project.overrides({
      'edges': [_edge(), _edge(), _edge(to: 'CartScreen')],
    });
    final view = project.apply();
    expect(_list(view, 'edges').map((e) => e['b']), [
      'CheckoutScreen',
      'CartScreen',
    ]);
    expect(view.coverage['routes']!.byOverride, 1);
    expect(view.status.applied, 2);
    expect(view.problems.single.entry, 'edges[1]');
    expect(view.problems.single.severity, ProblemSeverity.warning);
  });

  test('byOverride never makes resolved exceed total', () {
    project.overrides({
      'edges': [_edge()],
    });
    final view = project.apply(
      buildAtlas(
        extra: {
          'cov': {
            'routes': [3, 3],
          },
        },
      ),
    );
    expect(view.coverage['routes']!.byOverride, 0);
  });

  test('add links two screens without counting', () {
    project.overrides({
      'edges': [_edge(action: 'add', at: evidence(2))],
    });
    final view = project.apply();
    expect(_list(view, 'edges').single['l'], 2);
    expect(_list(view, 'unres'), hasLength(1));
    expect(view.coverage['routes']!.byOverride, 0);
  });

  test('unknown ids and unmatched entries are errors and are not applied', () {
    project.overrides({
      'edges': [_edge(to: 'Nowhere'), _edge(at: evidence(2))],
      'screens': [
        {
          'id': 'Nowhere',
          'action': 'enrich',
          'description': 'd',
          'evidence': evidence(1),
          'reason': 'why',
        },
        {
          'id': 'CartScreen',
          'action': 'enrich',
          'area': 'nope',
          'evidence': evidence(1),
          'reason': 'why',
        },
      ],
      'api': [
        _api('enrich', '/unknown', more: {'description': 'd'}),
        _api('resolve', '/v1/pay', method: 'GET'),
        _api('resolve', '/v1/pay', more: {'responseModel': 'Ghost'}),
        _api('resolve', '{x}'),
      ],
    });
    final view = project.apply();
    expect(
      _errors(view),
      containsAll(<Matcher>[
        contains('no screen "Nowhere"'),
        contains('no unresolved navigation at lib/cart.dart:2'),
        contains('no area "nope"'),
        contains('no request POST /unknown'),
        contains('no unresolved GET request'),
        contains('no model "Ghost"'),
        contains('"{x}" names no path'),
      ]),
    );
    expect(view.status.applied, 0);
    expect(view.status.invalid, 8);
    expect(view.map, buildAtlas().map);
  });

  test('a missing reason or evidence and odd shapes are errors', () {
    project.overrides({
      'edges': [
        _edge(reason: null),
        _edge(reason: '  '),
        {..._edge(), 'evidence': null},
        _edge(action: 'enrich'),
        'text',
      ],
      'api': {},
      'suppressions': [
        {'id': 'a|b|c'},
      ],
      'extra': 1,
    });
    final view = project.apply();
    expect(
      [
        for (final p in view.problems)
          if (p.severity == ProblemSeverity.error) p.entry,
      ],
      [
        'edges[0].reason',
        'edges[1].reason',
        'edges[2].evidence',
        'edges[3].action',
        'edges[4]',
        'api',
        'suppressions[0].reason',
      ],
    );
    expect(view.problems.where((p) => p.entry == 'extra'), hasLength(1));
    expect(view.status.invalid, 7);
  });

  test('bad paths are refused', () {
    final outside = Directory.systemTemp.createTempSync('atlas_out_');
    addTearDown(() => outside.deleteSync(recursive: true));
    File('${outside.path}/x.dart').writeAsStringSync('secret\n');
    Link(project.path('lib/out.dart')).createSync('${outside.path}/x.dart');
    Link(project.path('lib/dir')).createSync(outside.path);
    project.write('.env', 'secret\n');
    final bad = [
      '../x.dart',
      'lib/../../x.dart',
      '${outside.path}/x.dart',
      project.path(cartFile),
      r'lib\cart.dart',
      r'..\x.dart',
      'C:/x.dart',
      'lib/out.dart',
      'lib/dir/x.dart',
      '.env',
    ];
    project.overrides({
      'edges': [
        for (final file in bad)
          _edge(at: {'file': file, 'line': 1, 'text': 'secret'}),
        _edge(at: {'file': cartFile, 'line': 0}),
      ],
    });
    final view = project.apply();
    expect(view.status.invalid, bad.length + 1);
    expect(view.stale, isEmpty);
    expect(_list(view, 'edges'), isEmpty);
  });

  test('a moved line is used and reported, a stale one is not applied', () {
    project.write(cartFile, '// new\n$cartSource');
    project.overrides({
      'edges': [_edge(at: evidence(3))],
      'screens': [
        for (final at in [
          {'file': cartFile, 'line': 1, 'text': 'class Gone {}'},
          // "}" is on two lines, neither of them line 2.
          {'file': cartFile, 'line': 2, 'text': '}'},
          {'file': 'lib/gone.dart', 'line': 1, 'text': 'x'},
          {'file': cartFile, 'line': 99},
        ])
          {
            'id': 'CartScreen',
            'action': 'enrich',
            'description': 'd',
            'evidence': at,
            'reason': 'why',
          },
      ],
    });
    final view = project.apply(
      buildAtlas(
        extra: {
          'unres': [
            {'f': cartFile, 'l': 4, 'x': 'config.next'},
          ],
        },
      ),
    );
    expect(_list(view, 'edges').single['l'], 4);
    expect(view.problems.first.message, contains('now on line 4'));
    expect(view.problems.first.line, 4);
    expect(view.status.stale, 4);
    expect(view.stale.map((s) => s.entry), [
      'screens[0]',
      'screens[1]',
      'screens[2]',
      'screens[3]',
    ]);
    expect(_list(view, 'screens').first.containsKey('description'), isFalse);
  });

  test('evidence without text is accepted with a warning', () {
    project.overrides({
      'edges': [
        _edge(at: {'file': cartFile, 'line': 3}),
      ],
    });
    final view = project.apply();
    expect(view.status.applied, 1);
    expect(view.problems.single.message, contains('no "text"'));
  });

  test('resolves a request, then describes it, keeping the first source', () {
    project.overrides({
      'api': [
        _api('enrich', '/v1/pay', more: {'responseModel': 'List<Order>'}),
        _api('resolve', '/v1/pay', more: {'requestModel': 'Receipt'}),
        _api('resolve', '/v1/pay'),
        _api(
          'enrich',
          '/v1/pay/cards',
          method: 'get',
          line: 2,
          more: {'description': 'cards'},
        ),
        _api(
          'enrich',
          '/v1/pay/cards',
          method: 'GET',
          line: 2,
          more: {'description': 'other'},
        ),
      ],
    });
    final view = project.apply();
    final api = _list(view, 'api');
    expect(api[0]['u'], '/v1/pay');
    expect(api[0]['req'], 'Receipt');
    expect(api[0]['res'], 'List<Order>');
    expect((api[0]['src']! as Map)['kind'], 'override');
    expect(api[1]['description'], 'cards');
    expect(view.coverage['api']!.toJson(), {
      'total': 2,
      'resolved': 1,
      'byOverride': 1,
    });
    expect(view.status.applied, 3);
    expect(view.problems.map((p) => p.entry), ['api[2]', 'api[4]']);
  });

  test('screens get a description and an area', () {
    project.overrides({
      'screens': [
        {
          'id': 'CartScreen',
          'action': 'enrich',
          'description': 'The cart',
          'area': 'cart',
          'evidence': evidence(1),
          'reason': 'why',
        },
      ],
    });
    final screen = _list(project.apply(), 'screens').first;
    expect(screen['description'], 'The cart');
    expect(screen['area'], 'cart');
  });

  test('suppresses a finding only when all its ids are suppressed', () {
    final one = finding('empty-x', 'One');
    final two = finding('unused-package', 'two', [
      const Evidence('pubspec.yaml', 1),
      const Evidence('other.yaml', 1),
    ]);
    project.overrides({
      'suppressions': [
        {'id': 'empty-x|$cartFile|One', 'reason': 'wrong'},
        {'id': 'unused-package|pubspec.yaml|two', 'reason': 'half'},
        {'id': 'nothing|a|b', 'reason': 'typo'},
      ],
    });
    final view = project.apply(buildAtlas(findings: [one, two]));
    expect(view.findings, [two]);
    expect(view.suppressed.single.finding, one);
    expect(view.suppressed.single.reason, 'wrong');
    expect(view.status.suppressed, 1);
    expect(view.problems.map((p) => p.entry), [
      'suppressions[1]',
      'suppressions[2]',
    ]);
  });

  test('the atlas is byte-identical before and after', () {
    project.overrides({
      'edges': [_edge(), _edge(action: 'add', at: evidence(2))],
      'api': [_api('resolve', '/v1/pay')],
      'screens': [
        {
          'id': 'CartScreen',
          'action': 'enrich',
          'description': 'd',
          'evidence': evidence(1),
          'reason': 'why',
        },
      ],
    });
    final atlas = buildAtlas(findings: [finding('r', 't')]);
    final before = jsonEncode(atlas.toJson());
    final view = project.apply(atlas);
    expect(view.status.applied, 4);
    expect(jsonEncode(atlas.toJson()), before);
  });

  test('the loader refuses links, large files and bad JSON', () {
    void expectRefused(String message, {int? line}) {
      final layer = ProjectLayer.load(project.root);
      expect(layer.isEmpty, isFalse);
      expect(layer.problems.first.message, contains(message));
      expect(layer.problems.first.line, line);
    }

    const file = 'flutter_atlas/overrides.json';
    project.write(file, '{\n"schema": 1,\n oops }');
    expectRefused('not valid JSON', line: 3);
    project.write(file, '[1]');
    expectRefused('JSON object');
    project.write(file, '{"schema": 2}');
    expectRefused('"schema" must be 1');
    project.write(file, '{"schema":1}${' ' * (256 * 1024)}');
    expectRefused('larger than 256 KB');
    File(project.path(file)).writeAsBytesSync([0xff, 0xfe, 0x00]);
    expectRefused('not UTF-8');

    project.write('real/overrides.json', '{"schema":1}');
    File(project.path(file)).deleteSync();
    Link(project.path(file)).createSync(project.path('real/overrides.json'));
    expectRefused('symbolic link');

    Directory(project.path('flutter_atlas')).deleteSync(recursive: true);
    Link(project.path('flutter_atlas')).createSync(project.path('real'));
    expectRefused('symbolic link');
  });

  test('the loader refuses a linked views folder and view file', () {
    project.view('real', []);
    Link(
      project.path('flutter_atlas/views/copy.json'),
    ).createSync(project.path('flutter_atlas/views/real.json'));
    var view = project.apply();
    expect(view.views.first['error'], [contains('symbolic link')]);
    expect(view.views.last['title'], 'Title real');

    final folder = Directory(
      project.path('flutter_atlas/views'),
    ).renameSync(project.path('elsewhere'));
    Link(project.path('flutter_atlas/views')).createSync(folder.path);
    view = project.apply();
    expect(view.views, isEmpty);
    expect(view.problems.single.message, contains('symbolic link'));
  });
}
