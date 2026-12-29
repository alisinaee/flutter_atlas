import 'package:test/test.dart';

import 'map_fixture.dart';

void main() {
  test('records HTTP verb, path, owner and return type of client calls', () {
    final map = mapOfProject({
      'pubspec.yaml': 'name: demo\n',
      'lib/repo.dart': r'''
import 'package:dio/dio.dart';

class Repo {
  final Dio dio = Dio();
  Future<void> load() async { await dio.get('/api/items'); }
  Future<void> create() async { await dio.post('/api/items', data: {}); }
}
''',
    });

    final calls = listOf(map, 'api');
    expect(calls.map((c) => '${c['v']} ${c['u']}'),
        unorderedEquals(['GET /api/items', 'POST /api/items']));
    final load = calls.firstWhere((c) => c['m'] == 'load');
    expect(load['c'], 'Repo');
    expect(load['f'], 'lib/repo.dart');
    expect(load['ret'], 'Future<void>');
    expect(map['cov'], containsPair('api', [2, 2]));
  });

  test('a call whose URL is not a literal counts as unresolved coverage', () {
    final map = mapOfProject({
      'pubspec.yaml': 'name: demo\n',
      'lib/repo.dart': r'''
import 'package:dio/dio.dart';

class Repo {
  final Dio dio = Dio();
  Future<void> load(String path) async { await dio.get(path); }
}
''',
    });

    final cov = map['cov'] as Map;
    final api = cov['api'] as List;
    expect(api[0], 1);
    expect(api[1], lessThan(api[0] as int));
  });

  test('no client calls means an empty api list', () {
    final map = mapOfProject({
      'pubspec.yaml': 'name: demo\n',
      'lib/a.dart': 'class A {}\n',
    });
    expect(listOf(map, 'api'), isEmpty);
  });
}
