import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/src/project/custom_views.dart';
import 'package:flutter_atlas/src/project/project_layer.dart';
import 'package:flutter_atlas/src/report/html_report.dart';
import 'package:test/test.dart';

import 'fixture.dart';

const _hostile =
    '</script><img src=x onerror=alert(1)>\u2028\u2029 "\'\\ \u202E';

/// Every block type, with [s] in each free text field.
List<Object?> _blocks(String s) => [
  {
    'type': 'kpi_row',
    'title': s,
    'items': [
      {'label': s, 'value': s, 'evidence': evidence(1)},
    ],
  },
  {'type': 'markdown', 'content': s},
  {
    'type': 'data_table',
    'columns': [s],
    'rows': [
      [s],
      [
        {...evidence(1), 'label': s},
      ],
    ],
  },
  {
    'type': 'file_links',
    'items': [
      {...evidence(1), 'label': s},
    ],
  },
  {
    'type': 'flow_graph',
    'nodes': [
      {'id': s, 'label': s, 'evidence': evidence(1)},
    ],
    'edges': [
      {'from': s, 'to': s, 'label': s},
    ],
  },
  {
    'type': 'card_grid',
    'items': [
      {'title': s, 'text': s},
    ],
  },
];

void main() {
  late Project project;
  setUp(() => project = Project());

  /// The errors of a view holding only [block].
  List<String> errorsOf(Object? block) {
    project.view('v', [block]);
    final error = project.apply().views.single['error'];
    return (error as List<Object?>? ?? const []).cast();
  }

  void expectError(Object? block, String place, [String message = '']) {
    expect(
      errorsOf(block).single,
      allOf(startsWith('view "v", $place: '), contains(message)),
    );
  }

  test('resolves every block of a view', () {
    project.view('pay_1', [
      {
        'type': 'kpi_row',
        'items': [
          {
            'label': 'Endpoints',
            'count': {'kind': 'api', 'pathPrefix': '/v1/pay'},
            'tab': 'network',
          },
          {'label': 'Retries', 'value': 3, 'evidence': evidence(4)},
        ],
      },
      {
        'type': 'endpoint_list',
        'filter': {'pathPrefix': '/v1/pay', 'method': 'get'},
      },
      {
        'type': 'flow_graph',
        'nodes': [
          {'id': 'cart', 'screen': 'CartScreen'},
          {'id': 'end', 'label': 'Done', 'evidence': evidence(5)},
        ],
        'edges': [
          {'from': 'cart', 'to': 'end', 'label': 'Pay'},
        ],
      },
      {
        'type': 'data_table',
        'columns': ['Role', 'Source'],
        'rows': [
          ['admin', evidence(2)],
          [
            true,
            {'file': cartFile, 'line': 1, 'text': 'void pay() {'},
          ],
          [
            1,
            {'file': cartFile, 'line': 2, 'text': 'gone'},
          ],
        ],
      },
      {
        'type': 'card_grid',
        'items': [
          {'title': 'Cart', 'screen': 'CartScreen', 'tab': 'map'},
        ],
      },
    ]);
    final view = project.apply();
    final resolved = view.views.single;
    expect(resolved['group'], 'Project views');
    final blocks = (resolved['blocks']! as List).cast<Map<String, Object?>>();
    expect(blocks[0]['items'], [
      {'label': 'Endpoints', 'value': 1, 'computed': true, 'tab': 'network'},
      {
        'label': 'Retries',
        'value': 3,
        'computed': false,
        'evidence': {'file': cartFile, 'line': 4, 'state': 'valid'},
      },
    ]);
    expect(blocks[1]['items'], [1]);
    expect((blocks[2]['nodes']! as List).first, {
      'id': 'cart',
      'screen': 'CartScreen',
      'label': 'CartScreen',
    });
    expect(
      [for (final row in blocks[3]['rows']! as List) (row as List)[1]],
      [
        {'file': cartFile, 'line': 2, 'state': 'valid'},
        {'file': cartFile, 'line': 2, 'state': 'moved'},
        {'file': cartFile, 'line': 2, 'state': 'stale'},
      ],
    );
    expect(view.problems, hasLength(2));
  });

  test('counts each kind with its filters on the merged map', () {
    project.overrides({
      'suppressions': [
        {'id': 'b|$cartFile|two', 'reason': 'no'},
      ],
      'edges': [
        {
          'action': 'add',
          'from': 'CartScreen',
          'to': 'CheckoutScreen',
          'evidence': evidence(2),
          'reason': 'why',
        },
      ],
    });
    final counts = <Map<String, Object?>, int>{
      {'kind': 'screens'}: 2,
      {'kind': 'screens', 'pathPrefix': '/car'}: 1,
      {'kind': 'screens', 'area': 'cart'}: 2,
      {'kind': 'edges'}: 1,
      {'kind': 'api'}: 2,
      {'kind': 'api', 'method': 'post'}: 1,
      {'kind': 'api', 'pathPrefix': '{base}/v1'}: 1,
      {'kind': 'models'}: 7,
      {'kind': 'models', 'area': 'cart'}: 1,
      {'kind': 'storage'}: 1,
      {'kind': 'findings'}: 1,
      {'kind': 'findings', 'severity': 'bug'}: 0,
      {'kind': 'findings', 'rule': 'a', 'area': 'cart'}: 1,
      {'kind': 'logic'}: 0,
    };
    project.view('v', [
      {
        'type': 'kpi_row',
        'items': [
          for (final count in counts.keys) {'label': 'n', 'count': count},
        ],
      },
    ]);
    final view = project.apply(
      buildAtlas(findings: [finding('a', 'one'), finding('b', 'two')]),
    );
    final block = (view.views.single['blocks']! as List).single as Map;
    expect([
      for (final item in block['items'] as List) (item as Map)['value'],
    ], counts.values.toList());
  });

  test('every shape rule names view, block and field', () {
    final kpi = <String, Object?>{'label': 'n'};
    Object? row(Map<String, Object?> more) => {
      'type': 'kpi_row',
      'items': [
        {...kpi, ...more},
      ],
    };
    const at = 'block 0 (kpi_row), field "items[0]';
    expectError(row({}), '$at"', 'either "count" or "value"');
    expectError(
      row({
        'value': 1,
        'count': {'kind': 'api'},
      }),
      '$at"',
      'either',
    );
    expectError(row({'value': 1}), '$at.evidence"', 'must be an object');
    expectError(
      row({
        'count': {'kind': 'pizza'},
      }),
      '$at.count.kind"',
      'unknown kind',
    );
    expectError(
      row({
        'count': {'kind': 'edges', 'method': 'GET'},
      }),
      '$at.count.method"',
      'unknown filter',
    );
    expectError(
      row({
        'count': {'kind': 'api'},
        'tab': 'nowhere',
      }),
      '$at.tab"',
      'unknown tab',
    );
    expectError(
      {'type': 'video'},
      'block 0 (video), field "type"',
      'unknown block type',
    );
    expectError(
      {
        'type': 'flow_graph',
        'nodes': [
          {'id': 'a', 'screen': 'CartScreen'},
        ],
        'edges': [
          {'from': 'a', 'to': 'b'},
        ],
      },
      'block 0 (flow_graph), field "edges[0].to"',
      'not a declared node',
    );
    expectError({
      'type': 'flow_graph',
      'nodes': [
        {'id': 'a', 'label': 'L'},
      ],
    }, 'block 0 (flow_graph), field "nodes[0]"');
    expectError(
      {
        'type': 'flow_graph',
        'nodes': [
          {'id': 'a', 'screen': 'Ghost'},
        ],
      },
      'block 0 (flow_graph), field "nodes[0].screen"',
      'no screen "Ghost"',
    );
    expectError(
      {
        'type': 'data_table',
        'columns': ['a', 'b'],
        'rows': [
          ['x'],
        ],
      },
      'block 0 (data_table), field "rows[0]"',
      '2 cells',
    );
    expectError({
      'type': 'file_links',
      'items': [
        {'file': '../x', 'line': 1},
      ],
    }, 'block 0 (file_links), field "items[0]"');
    expectError({
      'type': 'endpoint_list',
      'filter': {'verb': 'GET'},
    }, 'block 0 (endpoint_list), field "filter.verb"');
  });

  test('enforces the limits', () {
    Map<String, Object?> table(int rows) => {
      'type': 'data_table',
      'columns': ['a'],
      'rows': [
        for (var i = 0; i < rows; i++) ['x'],
      ],
    };
    expect(errorsOf(table(500)), isEmpty);
    expectError(table(501), 'block 0 (data_table), field "rows"', '500');

    final text = {'type': 'markdown', 'content': 'x'};
    project.view('v', List.filled(30, text));
    expect(project.apply().views.single['blocks'], hasLength(30));
    project.view('v', List.filled(31, text));
    expect(project.apply().views.single['error'], [contains('at most 30')]);

    for (var i = 0; i < 21; i++) {
      project.view('v$i', [text]);
    }
    final view = project.apply();
    expect(view.views, hasLength(20));
    expect(view.problems.map((p) => p.message), contains(contains('first 20')));
  });

  test('a broken view keeps its tab and leaves the others alone', () {
    project.view('good', []);
    project.view('other', [], {'id': 'good'});
    project.view('bad-name', []);
    project.view('long', [], {'title': null});
    project.write('flutter_atlas/views/broken.json', '{');
    final view = project.apply();
    final byId = {for (final v in view.views) v['id']: v};
    expect(byId.keys, hasLength(view.views.length));
    expect(byId['good']!.containsKey('error'), isFalse);
    expect(byId['other']!['title'], 'Title other');
    expect(byId['other']!['error'], [contains('equal the file name')]);
    expect(byId['invalid_0']!['error'], [contains('a-z')]);
    expect(byId['long']!['error'], [contains('is required')]);
    expect(byId['broken']!['error'], [contains('not valid JSON')]);
  });

  test('warns about unknown keys, links that are not https and areas', () {
    project.view('v', [
      {
        'type': 'markdown',
        'content':
            '[a](https://ok.dev) [b](http://x.dev) [c](javascript:alert(1)) '
            '<file:///etc>',
        'color': 'red',
      },
      {
        'type': 'endpoint_list',
        'filter': {'area': 'nope'},
      },
    ]);
    final view = project.apply();
    expect(view.views.single.containsKey('error'), isFalse);
    expect(view.problems.map((p) => p.severity).toSet(), {
      ProblemSeverity.warning,
    });
    expect(
      view.problems.map((p) => p.message).join('\n'),
      allOf([
        contains('unknown key "color"'),
        contains('http://x.dev'),
        contains('javascript:alert(1'),
        contains('file:///etc'),
        contains('no area "nope"'),
        isNot(contains('ok.dev')),
      ]),
    );
  });

  test('hostile text stays data and cannot leave the script element', () {
    project.view('v', _blocks(_hostile), {
      'title': _hostile,
      'group': _hostile,
    });
    final view = project.apply();
    final resolved = view.views.single;
    expect(resolved['title'], _hostile);
    expect(resolved['group'], _hostile);
    expect(resolved['blocks'], hasLength(6));
    expect(jsonEncode(resolved), contains('onerror'));

    final encoded = encodeJsonForScript({'project': view.toPayload()});
    expect(encoded, isNot(contains('<')));
    expect(encoded, isNot(contains('\u2028')));
    expect(encoded, isNot(contains('\u2029')));
    final back = jsonDecode(encoded) as Map;
    expect(((back['project'] as Map)['views'] as List).single, resolved);
  });

  test('hostile text in ids, types and paths is only reported', () {
    for (final block in [
      {'type': _hostile},
      {
        'type': 'file_links',
        'items': [
          {'file': _hostile, 'line': 1, 'text': _hostile},
        ],
      },
      {
        'type': 'kpi_row',
        'items': [
          {
            'label': 'n',
            'count': {'kind': _hostile},
            'tab': _hostile,
          },
        ],
      },
    ]) {
      project.view('v', [block], {'id': _hostile});
      final view = project.apply();
      expect(view.views.single['error'], isNotEmpty);
      expect(encodeJsonForScript(view.toPayload()), isNot(contains('<')));
    }
  });

  test('knownTabs matches TABS of the page', () {
    final js = File('web/js/01-core.js').readAsStringSync();
    final list = RegExp(
      r'const TABS = \[(.*?)\n  \];',
      dotAll: true,
    ).firstMatch(js)![1]!;
    expect({
      for (final match in RegExp(r"\['(\w+)'").allMatches(list)) match[1]!,
    }, reportTabs);
  });

  test('a KPI may open another view of the project, not a missing one', () {
    List<Object?> linkTo(String tab) => [
      {
        'type': 'kpi_row',
        'items': [
          {
            'label': 'Requests',
            'count': {'kind': 'api'},
            'tab': tab,
          },
        ],
      },
    ];
    final project = Project()
      ..view('orders', linkTo('custom:orders'))
      ..view('broken', linkTo('custom:missing'));
    final layer = ProjectLayer.load(project.root);
    expect(layer.problems.map((problem) => problem.file), [
      'flutter_atlas/views/broken.json',
    ]);
  });
}
