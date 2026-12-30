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
    expect(
      calls.map((c) => '${c['v']} ${c['u']}'),
      unorderedEquals(['GET /api/items', 'POST /api/items']),
    );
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

  test(
    'extracts queryParams, headers, auth, request/response models and methodParams',
    () {
      final map = mapOfProject({
        'pubspec.yaml': 'name: demo\n',
        'lib/models.dart': r'''
class CreateOrderRequest {
  const CreateOrderRequest({required this.itemId, required this.qty});
  final String itemId;
  final int qty;
  Map<String, dynamic> toJson() => {'itemId': itemId, 'qty': qty};
}

class OrderResponse {
  const OrderResponse({required this.id, required this.total});
  final String id;
  final double total;
  factory OrderResponse.fromJson(Map<String, dynamic> json) =>
      OrderResponse(id: json['id'] as String, total: 0);
}
''',
        'lib/repo.dart': r'''
import 'package:dio/dio.dart';
import 'models.dart';

class OrderRepo {
  final Dio dio = Dio();
  Future<OrderResponse> createOrder(CreateOrderRequest body, {bool dryRun = false}) async {
    final res = await dio.post(
      'https://api.example.com/orders',
      queryParameters: dryRun ? {'dryRun': 'true'} : null,
      data: body.toJson(),
      options: Options(headers: {'Authorization': 'Bearer tok', 'X-Client': 'app'}),
    );
    return OrderResponse.fromJson(res.data as Map<String, dynamic>);
  }
}
''',
      });

      final call = listOf(map, 'api').single;
      expect(call['v'], 'POST');
      expect(call['req'], 'CreateOrderRequest');
      expect(call['res'], 'OrderResponse');
      expect(call['auth'], isTrue);
      expect(call['qp'], containsPair('dryRun', 'true'));
      expect(call['hdr'], containsPair('X-Client', 'app'));
      expect(call['bk'], unorderedEquals(['itemId', 'qty']));
      expect(call['mp'], isNotEmpty);
    },
  );

  test('resolves String.fromEnvironment defaultValue inside URLs', () {
    final map = mapOfProject({
      'pubspec.yaml': 'name: demo\n',
      'lib/repo.dart': r'''
import 'package:dio/dio.dart';

class Repo {
  final Dio dio = Dio();
  Future<void> ping() async {
    final host = String.fromEnvironment('API_HOST', defaultValue: 'https://api.example.com');
    await dio.get('$host/v1/ping');
  }
}
''',
    });

    final call = listOf(map, 'api').single;
    expect(call['u'], 'https://api.example.com/v1/ping');
  });
}
