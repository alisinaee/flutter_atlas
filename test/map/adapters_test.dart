import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/flutter_atlas.dart';
import 'package:test/test.dart';

import '../scan/fixture.dart';

const String _root = 'test/fixtures/custom_patterns';

typedef _Fact = String;

final Map<String, Object?> _truth =
    jsonDecode(File('$_root/truth.json').readAsStringSync())
        as Map<String, Object?>;

List<Map<String, Object?>> _rows(Map<String, Object?> from, String key) =>
    ((from[key] as List?) ?? const []).cast<Map<String, Object?>>();

List<_Fact> _sorted(Iterable<_Fact> facts) => facts.toList()..sort();

/// Every link, one per place, however many lists name it.
List<_Fact> _links(Map<String, Object?> map) => _sorted([
  for (final key in ['edges', 'ext', 'selfl'])
    for (final e in _rows(map, key)) '${e['b']} ${e['f']}:${e['l']}',
]);

List<_Fact> _requests(Map<String, Object?> map) => _sorted([
  for (final a in _rows(map, 'api')) '${a['v']} ${a['u']} ${a['f']}:${a['l']}',
]);

List<_Fact> _storage(Map<String, Object?> map) => _sorted([
  for (final s in _rows(map, 'store'))
    '${s['op']} ${s['k']} ${s['f']}:${s['l']}',
]);

List<_Fact> _holders(Map<String, Object?> map) =>
    _sorted([for (final l in _rows(map, 'logic')) '${l['n']}']);

void main() {
  late Map<String, Object?> plain;
  late Map<String, Object?> adapted;
  setUpAll(() async {
    plain = (await scanProject(_root, config: AtlasConfig())).map;
    adapted = (await scanProject(_root)).map;
  });

  test('without adapters only what can be followed is found', () {
    expect(_links(plain), [
      'HomeScreen lib/main.dart:11',
      'ProfileScreen lib/screens/home_screen.dart:39',
    ]);
    expect(_requests(plain), [
      'GET https://example.com/banners lib/data/gateways.dart:40',
    ]);
    expect(_storage(plain), isEmpty);
    expect(_holders(plain), isEmpty);
    expect(plain, isNot(contains('adp')));
  });

  test('adapters find every link, none twice', () {
    expect(
      _links(adapted),
      _sorted([
        for (final n in _rows(_truth, 'nav')) '${n['to']} ${n['f']}:${n['l']}',
      ]),
    );
    final how = {for (final e in _rows(adapted, 'edges')) e['b']: e['how']};
    expect(how['LoginScreen'], 'replace');
    expect(how['HelpSheet'], 'modal');
    expect(how['CartScreen'], 'push');
  });

  test('a destination that cannot be read is listed', () {
    expect(
      [
        for (final u in _rows(adapted, 'unres'))
          '${u['f']}:${u['l']} ${u['x']}',
      ],
      ['lib/screens/checkout_screen.dart:12 AppNav.open(next)'],
    );
  });

  test('adapters find every request, none twice', () {
    expect(
      _requests(adapted),
      _sorted([
        for (final a in _rows(_truth, 'api'))
          '${a['verb']} ${a['u']} ${a['f']}:${a['l']}',
      ]),
    );
    final byUrl = {for (final a in _rows(adapted, 'api')) a['u']: a};
    expect(byUrl['/me']!['qp'], {'full': 'true'});
    expect(
      _rows(adapted, 'api').where((a) => a['v'] == 'POST').map((a) => a['b']),
      contains('order'),
    );
  });

  test('adapters find every storage access and state holder', () {
    expect(
      _storage(adapted),
      _sorted([
        for (final s in _rows(_truth, 'storage'))
          '${s['op']} ${s['k']} ${s['f']}:${s['l']}',
      ]),
    );
    expect(
      _holders(adapted),
      _sorted([for (final s in _rows(_truth, 'state')) '${s['id']}']),
    );
    expect(_rows(adapted, 'logic').map((l) => l['k']).toSet(), {'Controller'});
  });

  test('says how often each adapter matched', () {
    final counts = {
      for (final a in _rows(adapted, 'adp')) '${a['k']} ${a['call']}': a['n'],
    };
    expect(counts, {
      'nav AppNav.open': 5,
      'nav AppNav.replace': 1,
      'nav openModal': 1,
      'nav AppRouter.goTo': 1,
      'api GatewayClient.send': 7,
      'api Gateway.post': 1,
      'api LegacyApi.load': 1,
      'state BaseController': 2,
      'storage AppKv.write': 4,
      'storage AppKv.read': 1,
      'storage AppKv.delete': 1,
      'storage rememberFlag': 1,
    });
  });

  test('a misspelt adapter matches nothing', () async {
    final map = (await scanProject(
      _root,
      config: AtlasConfig.parse(
        'nav_helpers: [{call: AppNav.opne, target_arg: 0}]',
      ),
    )).map;
    expect(map['adp'], [
      {'k': 'nav', 'call': 'AppNav.opne', 'n': 0},
    ]);
  });

  test('private helpers below an adapted one are not reported twice', () async {
    final fixture = Fixture({
      'pubspec.yaml': Fixture.pubspec,
      'lib/main.dart': '''
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class Api {
  Future<void> get(String path) => _raw(path);
  Future<void> _raw(String path) =>
      http.get(Uri.parse('https://example.com\$path'));
}

class Store {
  Store(this.prefs);
  final SharedPreferences prefs;
  Future<void> put(String key) => _raw(key);
  Future<void> _raw(String key) => prefs.setString(key, 'x');
}

void main() {
  Api().get('/a');
  Store(throw 0).put('seen');
}
''',
    });
    addTearDown(fixture.dispose);
    final map = (await scanProject(
      fixture.root,
      config: AtlasConfig.parse('''
api_clients: [{call: Api.get, path_arg: 0, method: GET}]
storage_clients: [{call: Store.put, op: write, key_arg: 0}]
'''),
    )).map;
    expect(_requests(map), ['GET /a lib/main.dart:19']);
    expect(_storage(map), ['write seen lib/main.dart:20']);
  });
}
